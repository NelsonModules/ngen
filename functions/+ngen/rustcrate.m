%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% result = ngen.rustcrate(TARGET, NAME, DESTINATION)
% result = ngen.rustcrate(TARGET, NAME, DESTINATION, 'Build', true, ...)
%   Scaffold a Rust cdylib/staticlib crate whose 'extern "C"' entry points match
%   an ngen descriptor, ready for the user to fill in and then link into a Nelson
%   builtin through the existing LANGUAGE='rust' gateway path (ngen.extension /
%   ngen.gateway bind an 'extern "C"' Rust symbol exactly like a C one).
%
%   TARGET is either a C header path (parsed with ngen.fromheader, pure-.m, no
%   toolchain) or a FUNCTIONS descriptor struct array (as ngen.gateway consumes).
%   For each bindable, by-value function ngen emits a
%       #[no_mangle] pub extern "C" fn <symbol>(<params>) -> <ret> { ... }
%   stub with a 'unimplemented!()' body and a TODO, so the crate compiles as-is.
%
%   Scope: 'extern "C"' scalar and array (raw-pointer) signatures - real numeric
%   scalars (f32/f64, i8..i64, u8..u64), logical (bool), a char input
%   (*const c_char), an opaque handle (*mut c_void) and '_array' pointers
%   (*const T input, *mut T output/in_out). OUT OF SCOPE (documented, not faked):
%   Rust structs / traits, transparent C structs, complex scalars, the
%   by-reference (Fortran) ABI - such a function is emitted as a COMMENTED stub
%   naming the reason, never a wrong signature.
%
%   Options:
%     'Build'   (logical, default false) run 'cargo build --release' when cargo is
%               on PATH; skipped (reported) when cargo is absent. The generation
%               itself never needs cargo.
%     'CrateType' (char/cellstr, default {'cdylib','staticlib'}) the Cargo [lib]
%               crate-type(s).
%     'Force'   (logical, default false) overwrite an existing crate directory.
%     'DryRun'  (logical, default false) return the planned file list; write
%               nothing.
%     'Module'  (char) the module name passed to ngen.fromheader (header TARGET);
%               default NAME.
%     'Namespace' (char) passed to ngen.fromheader for a header TARGET.
%     'Author' / 'License' / 'Description' / 'Version'  crate metadata.
%
%   Returns a struct RESULT with fields:
%     .name        the crate name.
%     .crate       the crate directory (DESTINATION/NAME).
%     .files       the created (or, on DryRun, planned) file paths (cellstr).
%     .functions   a struct array: symbol, signature (the Rust fn signature),
%                  supported (logical), reason (why unsupported, when applicable).
%     .descriptors the FUNCTIONS descriptors used.
%     .dryRun      true on a DryRun.
%     .cargo       true when cargo was found on PATH.
%     .built       true when a cargo build ran and succeeded.
%     .artifact    the built library path(s) (cellstr), empty when not built.
%     .summary     the printed "what you got / next step" lines (cellstr).
function varargout = rustcrate(TARGET, NAME, DESTINATION, opts)
  arguments
    TARGET
    NAME {ngen_mustBeValidName}
    DESTINATION {ngen_mustBeExistingDirectory}
    opts.Build (1,1) {mustBeNumericOrLogical} = false
    opts.CrateType {ngen_mustBeTextOrCellstr} = {'cdylib', 'staticlib'}
    opts.Force (1,1) {mustBeNumericOrLogical} = false
    opts.DryRun (1,1) {mustBeNumericOrLogical} = false
    opts.Module {ngen_mustBeOptionalName} = ''
    opts.Namespace {ngen_mustBeOptionalName} = ''
    opts.Author {ngen_mustBeMetaText} = ''
    opts.License {ngen_mustBeSpdxLicense} = ''
    opts.Description {ngen_mustBeMetaText} = ''
    opts.Version {ngen_mustBeVersion} = ''
  end
  name = char(NAME);
  dest = ngen_fwd_slash(char(DESTINATION));
  crateDir = [dest, '/', name];
  dryRun = logical(opts.DryRun);
  force = logical(opts.Force);
  crateTypes = ngen_as_cellstr(opts.CrateType);
  if isempty(crateTypes)
    crateTypes = {'cdylib', 'staticlib'};
  end
  meta = ngen_meta_from_opts(opts);

  % --- Resolve the descriptors: a header path (fromheader) or a FUNCTIONS struct.
  descriptors = ngen_rustcrate_resolve_descriptors(TARGET, name, char(opts.Module), char(opts.Namespace));
  if isempty(descriptors)
    error('ngen:noFunctions', 'ngen.rustcrate: no bindable functions found in the target.');
  end

  % --- Build the crate text (Cargo.toml + src/lib.rs) and the per-fn report. ---
  emitted = ngen_rustcrate_emit(name, descriptors, crateTypes, meta);

  result = struct();
  result.name = name;
  result.crate = crateDir;
  result.files = {};
  result.functions = emitted.functions;
  result.descriptors = descriptors;
  result.dryRun = dryRun;
  result.cargo = ngen_rustcrate_has_cargo();
  result.built = false;
  result.artifact = {};
  result.summary = {};

  cargoPath = [crateDir, '/Cargo.toml'];
  libPath = [crateDir, '/src/lib.rs'];
  readmePath = [crateDir, '/README.md'];
  planned = {crateDir, [crateDir, '/src'], cargoPath, libPath, readmePath};

  if dryRun
    result.files = planned;
    result.summary = ngen_rustcrate_summary(result);
    if nargout > 0
      varargout{1} = result;
    end
    return
  end

  % --- Create the crate tree. ------------------------------------------------
  if isdir(crateDir)
    if ~force
      error('ngen:targetAlreadyExistsNgenRustcrateSAlready', 'ngen.rustcrate: "%s" already exists; pass ''Force'', true to overwrite.', crateDir);
    end
    rmdir(crateDir, 's');
  end
  mkdir(crateDir);
  mkdir([crateDir, '/src']);
  filewrite(cargoPath, emitted.cargoToml);
  filewrite(libPath, emitted.libRs);
  filewrite(readmePath, ngen_rustcrate_readme(name, descriptors));
  result.files = {cargoPath, libPath, readmePath};

  % --- Optional cargo build (gated on cargo presence). -----------------------
  if logical(opts.Build)
    [result.built, result.artifact] = ngen_rustcrate_build(crateDir, name, result.cargo);
  end

  result.summary = ngen_rustcrate_summary(result);
  if nargout > 0
    varargout{1} = result;
  end
end
%=============================================================================
% Resolve the FUNCTIONS descriptors from a header path (via ngen.fromheader, the
% pure-.m backend) or accept a descriptor struct array directly.
function descriptors = ngen_rustcrate_resolve_descriptors(TARGET, name, moduleOpt, namespaceOpt)
  if isstruct(TARGET)
    descriptors = TARGET;
    return
  end
  if ~(ischar(TARGET) || (isstring(TARGET) && isscalar(TARGET)))
    error('ngen:invalidTargetNgenRustcrateTargetC', 'ngen.rustcrate: TARGET must be a C header path or a FUNCTIONS descriptor struct.');
  end
  header = char(TARGET);
  if ~isfile(header)
    error('ngen:existingFileExpectedExistingFileExpected', 'an existing file expected.');
  end
  moduleName = moduleOpt;
  if isempty(moduleName)
    moduleName = name;
  end
  descriptors = ngen.fromheader(header, 'Module', moduleName, 'Namespace', namespaceOpt);
end
%=============================================================================
% True when a 'cargo' executable is on PATH.
function tf = ngen_rustcrate_has_cargo()
  [status, ~] = system('cargo --version');
  tf = (status == 0);
end
%=============================================================================
% Run 'cargo build --release' and locate the produced library artifact(s).
function [built, artifacts] = ngen_rustcrate_build(crateDir, name, hasCargo)
  built = false;
  artifacts = {};
  if ~hasCargo
    fprintf('ngen.rustcrate: [skip] cargo not found on PATH; the crate was generated but not built.\n');
    return
  end
  here = pwd();
  cleanup = onCleanup(@() cd(here));
  cd(crateDir);
  [status, out] = system('cargo build --release');
  if status ~= 0
    fprintf('ngen.rustcrate: [warning] cargo build failed:\n%s\n', out);
    return
  end
  built = true;
  artifacts = ngen_rustcrate_find_artifacts([crateDir, '/target/release'], name);
end
%=============================================================================
% Scan target/release for the libraries the crate produced (platform-agnostic:
% .dll/.so/.dylib for cdylib, .lib/.a for staticlib, plus the import lib).
function artifacts = ngen_rustcrate_find_artifacts(releaseDir, name)
  artifacts = {};
  if ~isdir(releaseDir)
    return
  end
  underscored = strrep(name, '-', '_');
  patterns = {[name, '.*'], [underscored, '.*'], ['lib', underscored, '.*'], ['lib', name, '.*']};
  seen = {};
  for p = 1:numel(patterns)
    entries = dir([releaseDir, '/', patterns{p}]);
    for k = 1:numel(entries)
      if entries(k).isdir
        continue
      end
      [~, ~, ext] = fileparts(entries(k).name);
      if any(strcmpi(ext, {'.dll', '.so', '.dylib', '.lib', '.a'}))
        full = ngen_fwd_slash([releaseDir, '/', entries(k).name]);
        if ~any(strcmp(seen, full))
          seen{end + 1} = full; %#ok<AGROW>
        end
      end
    end
  end
  artifacts = seen;
end
%=============================================================================
% Print (and return) a concise summary and the next step.
function lines = ngen_rustcrate_summary(result)
  lines = {};
  nSupported = 0;
  for k = 1:numel(result.functions)
    if result.functions(k).supported
      nSupported = nSupported + 1;
    end
  end
  nSkipped = numel(result.functions) - nSupported;
  if result.dryRun
    lines{end + 1} = sprintf('ngen.rustcrate: [DryRun] planned crate "%s"', result.name);
  else
    lines{end + 1} = sprintf('ngen.rustcrate: crate "%s" ready', result.name);
    lines{end + 1} = sprintf('  crate: %s', result.crate);
  end
  lines{end + 1} = sprintf('  extern "C" stubs: %d   commented (out of scope): %d', nSupported, nSkipped);
  if result.built
    lines{end + 1} = sprintf('  built: %d artifact(s) in target/release.', numel(result.artifact));
  elseif ~result.dryRun
    if result.cargo
      lines{end + 1} = '  next: fill in the stubs, then run: cargo build --release';
    else
      lines{end + 1} = '  next: install Rust (cargo), fill in the stubs, then: cargo build --release';
    end
    lines{end + 1} = '  then link the produced library with ngen.extension(..., ''Language'', ''rust'').';
  end
  for k = 1:numel(lines)
    fprintf('%s\n', lines{k});
  end
end
%=============================================================================
