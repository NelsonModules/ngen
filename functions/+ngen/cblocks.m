%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% result = ngen.cblocks(HEADERPATH, NAME, DESTINATION)
% result = ngen.cblocks(HEADERPATH, NAME, DESTINATION, 'Library', LIB, 'IncludeDir', INC)
% result = ngen.cblocks(..., 'Include', RE, 'Exclude', RE, 'Namespace', NS, 'Build', tf)
%   Turn the scalar C functions of a header into DRAGGABLE nflow simulation
%   BLOCKS. Each pure algebraic scalar map -- N real scalar inputs
%   (double/float/intN/...) returning one real scalar -- becomes a native block
%   whose ALGEBRAIC handler reads the input ports, calls the native C function
%   directly (the plugin #includes the header and links the C library) and
%   drives the output port. The result is an nflow block plugin library: a
%   shared library loaded at runtime by nflow through the BlockPlugin.h C ABI.
%
%   It COMPOSES the other ngen verbs: ngen.fromheader parses the header,
%   ngen.blocklib's plugin scaffolding is reused for library.json / blocks.js /
%   icons, the native-call handlers are generated into <NAME>.cpp, the C library
%   is wired into the plugin CMake with the ngen.extension external-library
%   pattern, and ngen.doctor validates the manifest.
%
%   Functions that are NOT a simple algebraic scalar map (a pointer/array/string/
%   opaque/complex parameter or return, or a void return) cannot be expressed as
%   a scalar block; they are SKIPPED with a reason and reported, never silently
%   dropped.
%
%   HEADERPATH   an existing C header describing the library's public functions.
%   NAME         the block plugin library name (a valid identifier).
%   DESTINATION  an existing directory the library DESTINATION/NAME is created in.
%
%   Name-value options:
%     'Library'    (char | cellstr) the C library to make the native calls
%                  resolve. An entry with a source extension (.c/.cc/.cpp/.cxx)
%                  is COMPILED into the plugin; any other entry (a prebuilt
%                  .lib/.a/.so/.dll/.dylib) is LINKED into it.
%     'IncludeDir' (char | cellstr) include dir(s) where the header resolves. The
%                  header's own directory is always added.
%     'Include'    (char) a regexp; bind only C functions whose name matches.
%     'Exclude'    (char) a regexp; skip C functions whose name matches.
%     'Namespace'  (char, default '') when non-empty, prefix every block type as
%                  '<Namespace>_<function>' so several libraries can coexist.
%     'Force'      (logical, default false) overwrite DESTINATION/NAME if present.
%     'DryRun'     (logical, default false) write nothing; return the planned
%                  paths, the blocks that WOULD be created and the skipped set.
%     'Build'      (logical, default false) compile the plugin with ngen.build.
%     'Author' / 'License' / 'Description' / 'Version'  prefilled library.json
%                  metadata (see ngen.blocklib).
%     'Typemap' / 'Directives'  passed through to ngen.fromheader to resolve
%                  ambiguous C types / bindings declaratively.
%
%   Returns a struct RESULT:
%     .library      the created library directory (or planned target on DryRun).
%     .blocks       cellstr of the block types created (one per bound function).
%     .blockLabels  cellstr of the palette labels, aligned with .blocks.
%     .skipped      struct array {function, reason} of the functions not bound.
%     .descriptors  the fromheader FUNCTIONS descriptor array.
%     .header       the source header path.
%     .report       the ngen.doctor report of the generated library.
%     .cmakeFile    the patched CMakeLists.txt (non-DryRun).
%     .plannedPaths (DryRun only) the paths that would be created.
%     .artifacts    (Build only) the built plugin library path(s).
function varargout = cblocks(HEADERPATH, NAME, DESTINATION, opts)
  arguments
    HEADERPATH {ngen_mustBeExistingFile}
    NAME {ngen_mustBeValidName}
    DESTINATION {ngen_mustBeExistingDirectory}
    opts.Library {ngen_mustBeTextOrCellstr} = {}
    opts.IncludeDir {ngen_mustBeTextOrCellstr} = {}
    opts.Include {ngen_mustBeTextScalar} = ''
    opts.Exclude {ngen_mustBeTextScalar} = ''
    opts.Namespace {ngen_mustBeOptionalName} = ''
    opts.Force (1,1) {mustBeNumericOrLogical} = false
    opts.DryRun (1,1) {mustBeNumericOrLogical} = false
    opts.Build (1,1) {mustBeNumericOrLogical} = false
    opts.Author {ngen_mustBeMetaText} = ''
    opts.License {ngen_mustBeSpdxLicense} = ''
    opts.Description {ngen_mustBeMetaText} = ''
    opts.Version {ngen_mustBeVersion} = ''
    opts.Typemap {ngen_mustBeTypemapSource} = []
    opts.Directives {ngen_mustBeDirectivesSource} = []
  end
  headerPath = char(HEADERPATH);
  name = char(NAME);
  destination = char(DESTINATION);
  namespace = char(opts.Namespace);
  force = logical(opts.Force);
  dryRun = logical(opts.DryRun);
  doBuild = logical(opts.Build);
  meta = ngen_meta_from_opts(opts);

  % 1. Parse the header (pure-.m parser; no toolchain). Include / Exclude and the
  % type-resolution options thread straight through to ngen.fromheader.
  [descriptors, report] = ngen.fromheader(headerPath, 'Module', name, 'Namespace', namespace, ...
    'Include', char(opts.Include), 'Exclude', char(opts.Exclude), ...
    'Typemap', opts.Typemap, 'Directives', opts.Directives); %#ok<ASGLU>

  % 2. Select the pure scalar-in / scalar-out algebraic maps; report the rest.
  [rawSpecs, natives, skipped] = ngen_select_scalar_blocks(descriptors, namespace);
  ngen_cblocks_print_summary(headerPath, rawSpecs, skipped);
  if isempty(rawSpecs)
    error('ngen:noScalarBlocks', 'no scalar-in / scalar-out function was found in "%s"; nothing to turn into an nflow block (see the skipped list).', headerPath);
  end

  % Normalize the block specs (ports/geometry) and attach the native-call info.
  specs = ngen_parse_block_specs(rawSpecs);
  for k = 1:numel(specs)
    specs(k).nativeSymbol = natives{k}.symbol;
    specs(k).nativeReturnType = natives{k}.returnType;
    specs(k).nativeArgTypes = natives{k}.argTypes;
  end

  % C library wiring: the header include, its directory, and the source/lib split.
  [~, hbase, hext] = fileparts(headerPath);
  includes = {[hbase, hext]};
  incDirs = ngen_unique_paths([{ngen_dir_of(headerPath)}, ngen_as_cellstr(opts.IncludeDir)]);
  [sources, libs] = ngen_split_library_entries(ngen_as_cellstr(opts.Library));

  blockTypes = cell(1, numel(specs));
  blockLabels = cell(1, numel(specs));
  for k = 1:numel(specs)
    blockTypes{k} = specs(k).type;
    blockLabels{k} = specs(k).label;
  end

  result = struct();
  result.header = headerPath;
  result.descriptors = descriptors;
  result.blocks = blockTypes;
  result.blockLabels = blockLabels;
  result.skipped = skipped;

  % 3. (DryRun) plan the tree and stop.
  if dryRun
    result.dryRun = true;
    result.library = ngen_fwd_slash([destination, '/', name]);
    plan = ngen_scaffold(name, destination, 'nflow', force, true);
    plan = ngen_cblocks_plan_extra(plan, result.library, specs);
    result.plannedPaths = plan;
    if nargout > 0
      varargout{1} = result;
    end
    return
  end

  % 3. Scaffold the plugin tree, then emit the native-call artifacts and wire the
  % C library into the plugin CMake.
  target = ngen_fwd_slash(ngen_scaffold(name, destination, 'nflow', force, false, '', meta));
  ngen_generate_cblocks(name, target, specs, meta, includes, sources, libs, incDirs);
  result.library = target;
  result.cmakeFile = [target, '/CMakeLists.txt'];

  % 4. Validate the generated library.json against the nflow schema.
  result.report = ngen.doctor(target);

  % 5. (Build) compile the plugin against the Nelson SDK.
  if doBuild
    result.artifacts = ngen.build(target);
  end

  if nargout > 0
    varargout{1} = result;
  end
end
%=============================================================================
% Split the 'Library' entries into source files (compiled into the plugin) and
% prebuilt library files (linked into the plugin).
function [sources, libs] = ngen_split_library_entries(entries)
  sources = {};
  libs = {};
  srcExt = {'.c', '.cc', '.cpp', '.cxx', '.c++'};
  for k = 1:numel(entries)
    [~, ~, ext] = fileparts(entries{k});
    if any(strcmpi(srcExt, ext))
      sources{end + 1} = entries{k}; %#ok<AGROW>
    else
      libs{end + 1} = entries{k}; %#ok<AGROW>
    end
  end
end
%=============================================================================
function d = ngen_dir_of(p)
  d = ngen_fwd_slash(fileparts(p));
  if isempty(d)
    d = '.';
  end
end
%=============================================================================
function out = ngen_unique_paths(paths)
  out = {};
  for k = 1:numel(paths)
    p = ngen_fwd_slash(paths{k});
    if ~isempty(p) && ~any(strcmp(out, p))
      out{end + 1} = p; %#ok<AGROW>
    end
  end
end
%=============================================================================
function plan = ngen_cblocks_plan_extra(plan, target, specs)
  target = ngen_fwd_slash(target);
  plan{end + 1} = [target, '/icons'];
  for k = 1:numel(specs)
    plan{end + 1} = [target, '/icons/', specs(k).type, '.svg']; %#ok<AGROW>
  end
end
%=============================================================================
function ngen_cblocks_print_summary(headerPath, rawSpecs, skipped)
  fprintf('ngen.cblocks: %d scalar block(s), %d skipped from %s\n', ...
    numel(rawSpecs), numel(skipped), headerPath);
  for k = 1:numel(rawSpecs)
    fprintf('  block: %s (%d input(s) -> 1 output)\n', rawSpecs{k}.type, rawSpecs{k}.inputs);
  end
  for k = 1:numel(skipped)
    fprintf('  [skip] %s -- %s\n', skipped(k).function, skipped(k).reason);
  end
end
%=============================================================================
