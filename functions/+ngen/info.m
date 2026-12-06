%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% info = ngen.info(MODULEDIR)
%          ngen.info(MODULEDIR)
%   Read-only inspector: return (and, with no output, print) a compact summary
%   of the Nelson module rooted at MODULEDIR. Nothing is written or modified.
%
%   The returned struct has the fields:
%     .name          the module short name (module.json "module", else folder);
%     .title         the human title (module.json "title");
%     .kind          'builtin' when module.json "builtin" is true, else 'macro';
%     .version       the module.json "version";
%     .license       the module.json "license" (SPDX id);
%     .nelson        the required Nelson version range (module.json "nelson");
%     .dependencies  a cellstr of dependency names (module.json "dependencies");
%     .functions     the number of public functions (the .m files under
%                    functions/, excluding any private/ subtree);
%     .builtins      the number of builtins registered in the Gateway.cpp table
%                    (0 for a macro module);
%     .errors        the number of ngen.doctor errors;
%     .warnings      the number of ngen.doctor warnings;
%     .ok            true when ngen.doctor reports no error.
%
%   With no output requested, a tidy aligned summary is printed instead.
function varargout = info(NGEN_MODULEDIR)
  arguments
    NGEN_MODULEDIR {ngen_mustBeExistingDirectory}
  end
  moduleDir = ngen_fwd_slash(char(NGEN_MODULEDIR));

  s = struct();
  s.path = moduleDir;
  s.name = ngen_module_name_of(moduleDir);
  s.title = s.name;
  s.kind = 'macro';
  s.version = '';
  s.license = '';
  s.nelson = '';
  s.dependencies = {};
  s.functions = 0;
  s.builtins = 0;
  s.errors = 0;
  s.warnings = 0;
  s.ok = false;

  [manifest, ok, ~] = ngen_read_manifest(moduleDir);
  if ok
    if isfield(manifest, 'module') && ~isempty(manifest.module)
      s.name = char(manifest.module);
    end
    if isfield(manifest, 'title') && ~isempty(manifest.title)
      s.title = char(manifest.title);
    end
    if isfield(manifest, 'version') && ~isempty(manifest.version)
      s.version = char(manifest.version);
    end
    if isfield(manifest, 'license') && ~isempty(manifest.license)
      s.license = char(manifest.license);
    end
    if isfield(manifest, 'nelson') && ~isempty(manifest.nelson)
      s.nelson = char(manifest.nelson);
    end
    if isfield(manifest, 'builtin') && ~isempty(manifest.builtin) && logical(manifest.builtin)
      s.kind = 'builtin';
    end
    if isfield(manifest, 'dependencies')
      s.dependencies = ngen_info_dep_names(manifest.dependencies);
    end
  end

  % Public functions: the .m files under functions/, excluding any private/
  % subtree (private helpers are not part of the public API).
  s.functions = ngen_info_count_functions(moduleDir);

  % Builtins: the entries registered in the Gateway.cpp table.
  if strcmp(s.kind, 'builtin')
    s.builtins = ngen_info_count_builtins(moduleDir);
  end

  % Health: reuse ngen.doctor (read-only, no 'Fix').
  report = ngen.doctor(moduleDir);
  s.errors = numel(report.errors);
  s.warnings = numel(report.warnings);
  s.ok = logical(report.ok);

  if nargout > 0
    varargout{1} = s;
    return
  end
  ngen_info_print(s);
end
%=============================================================================
function names = ngen_info_dep_names(deps)
  names = {};
  if isstruct(deps)
    names = fieldnames(deps);
    names = names(:)';
  elseif iscell(deps)
    for k = 1:numel(deps)
      names{end + 1} = char(deps{k});
    end
  elseif ischar(deps) || isStringScalar(deps)
    t = strtrim(char(deps));
    if ~isempty(t)
      names = {t};
    end
  end
end
%=============================================================================
function n = ngen_info_count_functions(moduleDir)
  n = 0;
  functionsDir = [moduleDir, '/functions'];
  if ~isdir(functionsDir)
    return
  end
  files = ngen_collect_files(functionsDir, {'.m'});
  for k = 1:numel(files)
    p = ngen_fwd_slash(files{k});
    if isempty(regexp(p, '/private/', 'once'))
      n = n + 1;
    end
  end
end
%=============================================================================
function n = ngen_info_count_builtins(moduleDir)
  n = 0;
  gatewayCpp = [moduleDir, '/builtin/cpp/Gateway.cpp'];
  incDir = [moduleDir, '/builtin/include'];
  [descriptors, ~] = ngen_discover_existing_builtins(gatewayCpp, incDir);
  n = numel(descriptors);
end
%=============================================================================
function ngen_info_print(s)
  if isempty(s.dependencies)
    depText = sprintf('0');
  else
    depText = sprintf('%d (%s)', numel(s.dependencies), strjoin(s.dependencies, ', '));
  end
  rows = { ...
    'module', s.name; ...
    'title', s.title; ...
    'kind', s.kind; ...
    'version', s.version; ...
    'license', s.license; ...
    'nelson', s.nelson; ...
    'dependencies', depText; ...
    'functions', sprintf('%d', s.functions); ...
    'builtins', sprintf('%d', s.builtins); ...
    'doctor', sprintf('%d error(s), %d warning(s)', s.errors, s.warnings) };
  width = 0;
  for k = 1:size(rows, 1)
    width = max(width, length(rows{k, 1}));
  end
  fprintf('%s\n', ['ngen.info: ', s.path]);
  for k = 1:size(rows, 1)
    label = rows{k, 1};
    pad = repmat(' ', 1, width - length(label));
    value = rows{k, 2};
    if isempty(value)
      value = '-';
    end
    fprintf('  %s%s : %s\n', label, pad, value);
  end
end
%=============================================================================
