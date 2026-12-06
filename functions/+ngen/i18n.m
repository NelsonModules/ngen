%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% result = ngen.i18n(MODULEDIR)
% result = ngen.i18n(MODULEDIR, 'Locales', {'en_US','fr_FR'}, ...)
%   Generate (or refresh) the locale catalogs of a Nelson module so its user
%   interface strings (_()/_W()) and its own "<module>:*" error/warning
%   templates can be translated. It drives the native i18n extractors
%   (i18nHelpers extractUI/extractErrors) - no gettext tooling - and writes,
%   under MODULEDIR/locale:
%     <module>-ui-<locale>.json      keyed by the English source text.
%     <module>-errors-<locale>.json  keyed by the identifier, scoped to this
%                                    module's own "<module>:" namespace (generic
%                                    reusable "Nelson:" ids stay in the core).
%   The en_US catalog is regenerated from the sources; every other locale is
%   synchronized with i18nHelpers merge (new keys seeded empty, existing
%   translations preserved) and sorted. Load the catalogs at runtime with the
%   opt-in i18nHelpers('register', <module>, MODULEDIR) call (add it to the
%   module's etc/startup.m).
%
%   Options:
%     'Locales' (cellstr, default getavailablelanguages()) the locales to
%               produce. 'en_US' is always the extraction base.
%     'Name'    (char) module name override (default: module.json "module", or
%               the directory name).
%     'DryRun'  (logical, default false) return the planned file list; write
%               nothing.
%
%   Returns a struct RESULT with fields 'name', 'localeDir', 'files' (cellstr)
%   and 'dryRun'.
function varargout = i18n(MODULEDIR, opts)
  arguments
    MODULEDIR {ngen_mustBeExistingDirectory}
    opts.Locales = getavailablelanguages()
    opts.Name {ngen_mustBeMetaText} = ''
    opts.DryRun (1,1) {mustBeNumericOrLogical} = false
  end
  moduleDir = ngen_fwd_slash(char(MODULEDIR));
  name = char(opts.Name);
  if isempty(name)
    [manifest, ok] = ngen_read_manifest(moduleDir);
    if ok && isfield(manifest, 'module') && ~isempty(manifest.module)
      name = char(manifest.module);
    else
      name = ngen_module_name_of(moduleDir);
    end
  end
  locales = ngen_i18n_as_cellstr(opts.Locales);
  if ~any(strcmp(locales, 'en_US'))
    locales = [{'en_US'}, locales];
  end
  dryRun = logical(opts.DryRun);
  localeDir = [moduleDir, '/locale'];

  uiEn = [localeDir, '/', name, '-ui-en_US.json'];
  errEn = [localeDir, '/', name, '-errors-en_US.json'];

  result = struct();
  result.name = name;
  result.localeDir = localeDir;
  result.dryRun = dryRun;
  result.files = {};

  planned = {uiEn, errEn};
  for k = 1:numel(locales)
    loc = locales{k};
    if strcmp(loc, 'en_US')
      continue;
    end
    planned{end + 1} = [localeDir, '/', name, '-ui-', loc, '.json']; %#ok<AGROW>
    planned{end + 1} = [localeDir, '/', name, '-errors-', loc, '.json']; %#ok<AGROW>
  end

  if dryRun
    result.files = planned;
    if nargout > 0
      varargout{1} = result;
    end
    return;
  end

  if ~isdir(localeDir)
    mkdir(localeDir);
  end

  % --- UI catalog: extract from the sources. ----------------------------------
  i18nHelpers('extractUI', moduleDir, uiEn);
  ngen_i18n_finalize(uiEn);
  result.files = {uiEn};

  % --- Errors catalog: extract, then scope to this module's namespace. --------
  % Core identifiers a module merely re-raises (e.g. Nelson:dlmake:failed) are
  % dropped; an empty catalog is still written as {} so the file always exists.
  i18nHelpers('extractErrors', moduleDir, errEn);
  i18nHelpers('namespace', errEn, [name, ':']);
  ngen_i18n_finalize(errEn);
  result.files{end + 1} = errEn;

  % --- Other locales: sync keys, preserve existing translations. --------------
  for k = 1:numel(locales)
    loc = locales{k};
    if strcmp(loc, 'en_US')
      continue;
    end
    uiLoc = [localeDir, '/', name, '-ui-', loc, '.json'];
    ngen_i18n_ensure_json(uiLoc);
    i18nHelpers('merge', uiEn, uiLoc);
    ngen_i18n_finalize(uiLoc);
    result.files{end + 1} = uiLoc; %#ok<AGROW>

    errLoc = [localeDir, '/', name, '-errors-', loc, '.json'];
    ngen_i18n_ensure_json(errLoc);
    i18nHelpers('merge', errEn, errLoc);
    ngen_i18n_finalize(errLoc);
    result.files{end + 1} = errLoc; %#ok<AGROW>
  end

  if nargout == 0
    fprintf('ngen.i18n: locale catalogs for "%s" written under %s\n', name, localeDir);
    fprintf('  add to etc/startup.m:  i18nHelpers(''register'', ''%s'', modulepath(''%s''));\n', ...
      name, name);
  else
    varargout{1} = result;
  end
end
%=============================================================================
function ngen_i18n_ensure_json(jsonFile)
  if ~isfile(jsonFile)
    filewrite(jsonFile, sprintf('{}\n'));
  end
end
%=============================================================================
function tf = ngen_i18n_json_has_entries(jsonFile)
  tf = false;
  if ~isfile(jsonFile)
    return;
  end
  try
    data = jsondecode(jsonFile, '-file');
  catch
    return;
  end
  tf = isstruct(data) && ~isempty(fieldnames(data));
end
%=============================================================================
% Sort a non-empty catalog; normalize an empty (or degenerate 'null') one to a
% stable '{}' so the file always exists and is valid JSON for a translator.
function ngen_i18n_finalize(jsonFile)
  if ngen_i18n_json_has_entries(jsonFile)
    i18nHelpers('sort', jsonFile, jsonFile);
  else
    filewrite(jsonFile, sprintf('{}\n'));
  end
end
%=============================================================================
function c = ngen_i18n_as_cellstr(value)
  if ischar(value)
    c = {value};
  elseif iscell(value)
    c = value;
  elseif isstring(value)
    c = cellstr(value);
  else
    error('ngen:i18n', 'Locales must be a cellstr, string array or char.');
  end
  c = c(:)';
end
%=============================================================================
