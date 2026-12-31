%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% report = ngen.doctor(MODULEDIR)
% report = ngen.doctor(MODULEDIR, 'Fix', true)
%   Validate the STRUCTURE and manifest of a generated module (or nflow block
%   library) rooted at MODULEDIR and return a report struct with fields:
%     .ok       logical, true when there are no errors;
%     .errors   cellstr of structural/manifest problems;
%     .warnings cellstr of non-fatal advisories;
%     .fixed    cellstr of the repairs applied (empty unless 'Fix' is true).
%
%   The target kind is auto-detected. When MODULEDIR has a library.json it is
%   validated against the nflow block-library schema (id, title, version,
%   format, native|builtin, and each blocks[] entry: type, label, phases,
%   ports). Otherwise a module.json is expected and the module layout is checked:
%   module.json is valid JSON with the required fields; loader.m, etc/startup.m
%   and etc/finish.m are present and reference the module name; functions/
%   exists; a "builtin": true module also has builtin/cpp, builtin/include, a
%   Gateway.cpp and a builder.m (the native build is driven by builder.m via
%   dlgeneratemake/dlmake; no CMakeLists.txt is scaffolded). Missing tests/ and
%   help/ are warnings.
%
%   'Fix' (logical, default false): when true, repair what is safely repairable
%   for a MODULE target (never for a block library) BEFORE reporting, and list
%   the repairs in .fixed. The repairs are:
%     - regenerate loader.m (via nmm_build_loader) when it is missing or does not
%       reference the module name;
%     - add missing REQUIRED module.json fields ("version" -> "1.0.0", "title" ->
%       the module name), creating a minimal module.json when it is absent;
%     - create the missing tests/ and help/ skeleton directories;
%     - backfill the missing HYGIENE files (LICENSE, .gitignore, .editorconfig,
%       .nmignore, CHANGELOG.md, nelson-format.json and the
%       .github/workflows/tests.yml CI workflow) from the same templates the
%       scaffolding uses, filling license/author from module.json, without
%       clobbering any hygiene file already present.
%   Missing hygiene files are reported as warnings when NOT fixing.
%   ngen.doctor never fabricates source it cannot know (it does NOT invent a
%   Gateway.cpp, a builder.m or functions/), so those stay as remaining
%   errors for the maintainer to resolve. A second ngen.doctor run then reports
%   the fixed items clean.
function varargout = doctor(NGEN_MODULEDIR, opts)
  arguments
    NGEN_MODULEDIR {ngen_mustBeExistingDirectory}
    opts.Fix (1,1) {mustBeNumericOrLogical} = false
  end
  moduleDir = ngen_fwd_slash(char(NGEN_MODULEDIR));
  errors = {};
  warnings = {};
  fixed = {};
  hasLibrary = isfile([moduleDir, '/library.json']);
  hasModule = isfile([moduleDir, '/module.json']);
  % Repair a module target first (a block library is never auto-repaired), so
  % the report below reflects the post-fix state.
  if logical(opts.Fix) && ~hasLibrary && (hasModule || ngen_looks_like_module(moduleDir))
    fixed = ngen_apply_module_fixes(moduleDir);
    hasModule = isfile([moduleDir, '/module.json']);
  end
  if hasLibrary
    [libErr, libWarn] = ngen_check_library_json([moduleDir, '/library.json']);
    errors = [errors, libErr];
    warnings = [warnings, libWarn];
  elseif hasModule
    [errors, warnings] = ngen_check_module_structure(moduleDir, errors, warnings);
  else
    errors{end + 1} = 'no module.json or library.json found (not a module or block library).';
  end
  report = struct();
  report.ok = isempty(errors);
  report.errors = errors;
  report.warnings = warnings;
  report.fixed = fixed;
  if nargout > 0
    varargout{1} = report;
    return
  end
  % No output requested: print a compact pass/fail summary instead of dumping
  % the raw struct.
  ngen_doctor_print(report);
end
%=============================================================================
function ngen_doctor_print(report)
  if report.ok
    status = 'OK';
  else
    status = 'FAILED';
  end
  fprintf('ngen.doctor: %s - %d error(s), %d warning(s)\n', ...
    status, numel(report.errors), numel(report.warnings));
  for k = 1:numel(report.errors)
    fprintf('  [error]   %s\n', report.errors{k});
  end
  for k = 1:numel(report.warnings)
    fprintf('  [warning] %s\n', report.warnings{k});
  end
  if isfield(report, 'fixed')
    for k = 1:numel(report.fixed)
      fprintf('  [fixed]   %s\n', report.fixed{k});
    end
  end
end
%=============================================================================
% True when MODULEDIR looks like a module even without a module.json (so 'Fix'
% can recreate a minimal manifest for it), i.e. it carries a loader, a
% functions/ tree or an etc/ tree.
function tf = ngen_looks_like_module(moduleDir)
  tf = isfile([moduleDir, '/loader.m']) || isdir([moduleDir, '/functions']) || isdir([moduleDir, '/etc']);
end
%=============================================================================
% Apply the safe module repairs and return a cellstr describing each one.
function fixed = ngen_apply_module_fixes(moduleDir)
  fixed = {};
  dirName = ngen_module_name_of(moduleDir);
  jsonPath = [moduleDir, '/module.json'];
  [manifest, ok, ~] = ngen_read_manifest(moduleDir);
  if ~ok || ~isstruct(manifest)
    manifest = struct();
  end
  % Resolve the module name to reference: an existing "module" field, else the
  % existing "title", else the directory name.
  if isfield(manifest, 'module') && ~isempty(manifest.module)
    moduleName = char(manifest.module);
  elseif isfield(manifest, 'title') && ~isempty(manifest.title)
    moduleName = char(manifest.title);
  else
    moduleName = dirName;
  end
  % module.json: create it (minimal) if absent, then add the required fields.
  manifestChanged = false;
  createdManifest = false;
  if ~isfile(jsonPath)
    manifest = struct();
    manifest.module = moduleName;
    manifestChanged = true;
    createdManifest = true;
  end
  if ~isfield(manifest, 'title') || isempty(manifest.title)
    manifest.title = moduleName;
    manifestChanged = true;
  end
  if ~isfield(manifest, 'version') || isempty(manifest.version)
    manifest.version = '1.0.0';
    manifestChanged = true;
  end
  if manifestChanged
    filewrite(jsonPath, jsonencode(manifest), 'unix');
    if createdManifest
      fixed{end + 1} = 'created a minimal module.json with the required fields.';
    else
      fixed{end + 1} = 'added the missing required module.json field(s) (title/version).';
    end
  end
  % loader.m: regenerate when missing or not referencing the module name.
  loaderPath = [moduleDir, '/loader.m'];
  needLoader = ~isfile(loaderPath) || ~ngen_references_name(loaderPath, moduleName);
  if needLoader
    nmm_build_loader(moduleName, moduleDir);
    fixed{end + 1} = 'regenerated loader.m.';
  end
  % tests/ and help/ skeleton directories (were only warnings when missing).
  for d = {'tests', 'help'}
    rel = d{1};
    p = [moduleDir, '/', rel];
    if ~isdir(p)
      mkdir(p);
      filewrite([p, '/.gitkeep'], '', 'unix');
      fixed{end + 1} = ['created the ', rel, '/ directory.'];
    end
  end
  % Backfill the missing hygiene files (LICENSE, .gitignore, .editorconfig,
  % .nmignore, CHANGELOG.md, nelson-format.json, the CI workflow) from the SAME
  % templates the scaffolding uses, filling license/author from module.json,
  % without clobbering any that exist.
  meta = ngen_doctor_hygiene_meta(manifest);
  created = ngen_scaffold_hygiene(moduleDir, meta, '', true);
  for k = 1:numel(created)
    rel = ngen_doctor_relpath(moduleDir, created{k});
    fixed{end + 1} = ['backfilled the hygiene file ', rel, '.'];
  end
end
%=============================================================================
% Build the hygiene metadata (license / author / version) from the module.json
% manifest; empty fields fall back to the scaffolding defaults.
function meta = ngen_doctor_hygiene_meta(manifest)
  meta = struct();
  meta.License = '';
  meta.Author = '';
  meta.Version = '';
  if isstruct(manifest)
    if isfield(manifest, 'license') && ~isempty(manifest.license)
      meta.License = char(manifest.license);
    end
    if isfield(manifest, 'authors') && ~isempty(manifest.authors)
      authors = cellstr(manifest.authors);
      meta.Author = authors{1};
    elseif isfield(manifest, 'author') && ~isempty(manifest.author)
      meta.Author = char(manifest.author);
    end
    if isfield(manifest, 'version') && ~isempty(manifest.version)
      meta.Version = char(manifest.version);
    end
  end
end
%=============================================================================
% The hygiene files ngen.doctor tracks (relative to the module root).
function rels = ngen_doctor_hygiene_files()
  rels = {'LICENSE', '.gitignore', '.editorconfig', '.nmignore', 'CHANGELOG.md', ...
    'nelson-format.json', '.github/workflows/tests.yml'};
end
%=============================================================================
function rel = ngen_doctor_relpath(moduleDir, fullPath)
  rel = strrep(fullPath, [moduleDir, '/'], '');
end
%=============================================================================
function [errors, warnings] = ngen_check_module_structure(moduleDir, errors, warnings)
  [manifest, ok, err] = ngen_read_manifest(moduleDir);
  if ~ok
    errors{end + 1} = err;
    moduleName = ngen_module_name_of(moduleDir);
    isBuiltin = false;
  else
    if ~isfield(manifest, 'title') || isempty(manifest.title)
      errors{end + 1} = 'module.json: missing required field "title".';
    end
    % The loader and etc scripts reference the module identifier (the name
    % passed to addmodule), which is the "module" field; "title" is a human
    % label that may differ. Prefer "module", then "title", then the folder.
    if isfield(manifest, 'module') && ~isempty(manifest.module)
      moduleName = char(manifest.module);
    elseif isfield(manifest, 'title') && ~isempty(manifest.title)
      moduleName = char(manifest.title);
    else
      moduleName = ngen_module_name_of(moduleDir);
    end
    if ~isfield(manifest, 'version') || isempty(manifest.version)
      errors{end + 1} = 'module.json: missing required field "version".';
    end
    isBuiltin = isfield(manifest, 'builtin') && ~isempty(manifest.builtin) && logical(manifest.builtin);
  end
  % Loader and etc scripts: present and referencing the module name.
  errors = ngen_require_file(errors, [moduleDir, '/loader.m'], 'loader.m is missing.');
  if isfile([moduleDir, '/loader.m']) && ~ngen_references_name([moduleDir, '/loader.m'], moduleName)
    errors{end + 1} = ['loader.m does not reference the module name "', moduleName, '".'];
  end
  for f = {'etc/startup.m', 'etc/finish.m'}
    rel = f{1};
    p = [moduleDir, '/', rel];
    if ~isfile(p)
      errors{end + 1} = [rel, ' is missing.'];
    elseif ~ngen_references_name(p, moduleName)
      warnings{end + 1} = [rel, ' does not reference the module name "', moduleName, '".'];
    end
  end
  if ~isdir([moduleDir, '/functions'])
    errors{end + 1} = 'functions/ directory is missing.';
  end
  if isBuiltin
    errors = ngen_require_dir(errors, [moduleDir, '/builtin/cpp'], 'builtin/cpp/ is missing (builtin module).');
    errors = ngen_require_dir(errors, [moduleDir, '/builtin/include'], 'builtin/include/ is missing (builtin module).');
    % A freshly scaffolded builtin has no builtins yet, so Gateway.cpp is only
    % generated (by build_gateway) once one is added: treat its absence as a
    % warning when the generator script is present, an error otherwise.
    if isfile([moduleDir, '/builtin/cpp/Gateway.cpp'])
      % Gateway present, nothing to report.
    elseif isfile([moduleDir, '/build_gateway.m'])
      warnings{end + 1} = 'builtin/cpp/Gateway.cpp not generated yet (run build_gateway once a builtin is added).';
    else
      errors{end + 1} = 'builtin/cpp/Gateway.cpp is missing (builtin module).';
    end
    % The native build is driven by builder.m (dlgeneratemake/dlmake); no
    % CMakeLists.txt is scaffolded, so require the build entrypoint instead.
    errors = ngen_require_file(errors, [moduleDir, '/builder.m'], 'builder.m is missing (builtin module).');
  end
  if ~isdir([moduleDir, '/tests'])
    warnings{end + 1} = 'tests/ directory is missing.';
  end
  if ~isdir([moduleDir, '/help'])
    warnings{end + 1} = 'help/ directory is missing.';
  end
  % Hygiene files (missing ones are warnings; 'Fix' backfills them).
  rels = ngen_doctor_hygiene_files();
  for k = 1:numel(rels)
    if ~isfile([moduleDir, '/', rels{k}])
      warnings{end + 1} = [rels{k}, ' is missing (run ngen.doctor with ''Fix'', true to backfill it).'];
    end
  end
end
%=============================================================================
function errors = ngen_require_file(errors, path, message)
  if ~isfile(path)
    errors{end + 1} = message;
  end
end
%=============================================================================
function errors = ngen_require_dir(errors, path, message)
  if ~isdir(path)
    errors{end + 1} = message;
  end
end
%=============================================================================
function tf = ngen_references_name(path, moduleName)
  tf = false;
  if ~isfile(path) || isempty(moduleName)
    return
  end
  content = fileread(path);
  tf = contains(content, ['''', moduleName, '''']) || contains(content, ['"', moduleName, '"']);
end
%=============================================================================
