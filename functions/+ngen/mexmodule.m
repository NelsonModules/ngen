%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% result = ngen.mexmodule(NAME, DESTINATION)
% result = ngen.mexmodule(NAME, DESTINATION, 'Build', true, ...)
%   Scaffold a MEX project - a C source with a 'mexFunction' entry point plus the
%   build wiring - so ngen can bootstrap a MEX-based Nelson function built with
%   Nelson's own 'mex' command (module mex). The generated project is a working,
%   runnable starting point (a trivial "add two real double scalars" mexFunction)
%   the user replaces with their own body.
%
%   A directory DESTINATION/NAME is created holding:
%     <NAME>.c        the mexFunction source (a working template + a TODO).
%     build_<NAME>.m  a build script that compiles it with mex(...) (guarding the
%                     Windows compiler setup) and addpath()s the result.
%     README.md       how to build and call the MEX function.
%
%   Options:
%     'Build'   (logical, default false) compile the MEX now with Nelson's mex(),
%               after ensuring a compiler (configuremsvc on Windows). Skipped and
%               reported when no compiler is available. Generation needs no
%               compiler.
%     'Force'   (logical, default false) overwrite an existing project directory.
%     'DryRun'  (logical, default false) return the planned file list; write
%               nothing.
%     'Author' / 'License' / 'Description' / 'Version'  file-header metadata.
%
%   Scope: a basic scalar mexFunction template (the standard mxArray API is
%   available to the user in the generated source). OUT OF SCOPE (the user writes
%   it): the full MX API surface - this verb bootstraps the project, it does not
%   generate arbitrary marshalling.
%
%   Returns a struct RESULT with fields:
%     .name        the MEX function name.
%     .project     the project directory (DESTINATION/NAME).
%     .source      the generated '<NAME>.c' path.
%     .buildScript the generated 'build_<NAME>.m' path.
%     .files       the created (or, on DryRun, planned) file paths (cellstr).
%     .dryRun      true on a DryRun.
%     .built       true when a mex build ran and succeeded.
%     .artifact    the built MEX binary path, '' when not built.
%     .mexext      the platform MEX extension (when known).
%     .summary     the printed "what you got / next step" lines (cellstr).
function varargout = mexmodule(NAME, DESTINATION, opts)
  arguments
    NAME {ngen_mustBeValidName}
    DESTINATION {ngen_mustBeExistingDirectory}
    opts.Build (1,1) {mustBeNumericOrLogical} = false
    opts.Force (1,1) {mustBeNumericOrLogical} = false
    opts.DryRun (1,1) {mustBeNumericOrLogical} = false
    opts.Author {ngen_mustBeMetaText} = ''
    opts.License {ngen_mustBeSpdxLicense} = ''
    opts.Description {ngen_mustBeMetaText} = ''
    opts.Version {ngen_mustBeVersion} = ''
  end
  name = char(NAME);
  dest = ngen_fwd_slash(char(DESTINATION));
  projectDir = [dest, '/', name];
  dryRun = logical(opts.DryRun);
  force = logical(opts.Force);
  meta = ngen_meta_from_opts(opts);

  sourcePath = [projectDir, '/', name, '.c'];
  buildPath = [projectDir, '/build_', name, '.m'];
  readmePath = [projectDir, '/README.md'];

  result = struct();
  result.name = name;
  result.project = projectDir;
  result.source = sourcePath;
  result.buildScript = buildPath;
  result.files = {};
  result.dryRun = dryRun;
  result.built = false;
  result.artifact = '';
  result.mexext = '';
  result.summary = {};

  if dryRun
    result.files = {projectDir, sourcePath, buildPath, readmePath};
    result.summary = ngen_mexmodule_summary(result);
    if nargout > 0
      varargout{1} = result;
    end
    return
  end

  % --- Create the project tree. ----------------------------------------------
  if isdir(projectDir)
    if ~force
      error('ngen:targetAlreadyExistsNgenMexmoduleSAlready', 'ngen.mexmodule: "%s" already exists; pass ''Force'', true to overwrite.', projectDir);
    end
    rmdir(projectDir, 's');
  end
  mkdir(projectDir);
  emitted = ngen_mexmodule_emit(name, meta);
  filewrite(sourcePath, emitted.cSource);
  filewrite(buildPath, emitted.buildScript);
  filewrite(readmePath, emitted.readme);
  result.files = {sourcePath, buildPath, readmePath};

  % --- Optional build with Nelson's mex(). -----------------------------------
  if logical(opts.Build)
    [result.built, result.artifact, result.mexext] = ngen_mexmodule_build(projectDir, name);
  end

  result.summary = ngen_mexmodule_summary(result);
  if nargout > 0
    varargout{1} = result;
  end
end
%=============================================================================
% Compile the generated MEX with Nelson's mex(), ensuring a compiler first.
% Returns built / artifact / mexext. A missing compiler is a clean skip.
function [built, artifact, mexextValue] = ngen_mexmodule_build(projectDir, name)
  built = false;
  artifact = '';
  mexextValue = ngen_mexmodule_mexext();
  if ispc() && ~havecompiler()
    try
      configuremsvc();
    catch
    end
  end
  if ~havecompiler()
    fprintf('ngen.mexmodule: [skip] no C compiler available; the project was generated but not built.\n');
    return
  end
  here = pwd();
  cleanup = onCleanup(@() cd(here));
  cd(projectDir);
  try
    mex([name, '.c']);
  catch ex
    fprintf('ngen.mexmodule: [warning] mex build failed: %s\n', ex.message);
    return
  end
  candidate = [projectDir, '/', name];
  if ~isempty(mexextValue)
    candidate = [candidate, '.', mexextValue];
  end
  if isfile(candidate)
    built = true;
    artifact = ngen_fwd_slash(candidate);
  else
    % Fall back to a scan for the produced binary of any known extension.
    artifact = ngen_mexmodule_find_binary(projectDir, name);
    built = ~isempty(artifact);
  end
end
%=============================================================================
% The platform MEX extension, when mexext() is available.
function ext = ngen_mexmodule_mexext()
  ext = '';
  if exist('mexext') ~= 0
    try
      ext = char(mexext());
    catch
      ext = '';
    end
  end
end
%=============================================================================
% Scan the project directory for the built MEX binary (name.<known ext>).
function artifact = ngen_mexmodule_find_binary(projectDir, name)
  artifact = '';
  exts = {'nexw64', 'nexa64', 'nexmaci64', 'nexmaca64', ...
    'mexw64', 'mexa64', 'mexmaci64', 'mexmaca64', 'dll', 'so', 'dylib'};
  for k = 1:numel(exts)
    p = [projectDir, '/', name, '.', exts{k}];
    if isfile(p)
      artifact = ngen_fwd_slash(p);
      return
    end
  end
end
%=============================================================================
% Print (and return) a concise summary and the next step.
function lines = ngen_mexmodule_summary(result)
  lines = {};
  if result.dryRun
    lines{end + 1} = sprintf('ngen.mexmodule: [DryRun] planned MEX project "%s"', result.name);
  else
    lines{end + 1} = sprintf('ngen.mexmodule: MEX project "%s" ready', result.name);
    lines{end + 1} = sprintf('  project: %s', result.project);
    lines{end + 1} = sprintf('  source : %s', result.source);
  end
  if result.built
    lines{end + 1} = sprintf('  built  : %s', result.artifact);
    lines{end + 1} = sprintf('  try it : addpath(''%s''); %s(2, 3)', result.project, result.name);
  elseif ~result.dryRun
    lines{end + 1} = sprintf('  next   : run build_%s (or mex(''%s.c'')), then call %s(...)', ...
      result.name, result.name, result.name);
  end
  for k = 1:numel(lines)
    fprintf('%s\n', lines{k});
  end
end
%=============================================================================
