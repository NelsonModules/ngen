%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Graphical wizard behind ngen.newmodule. Builds the uifigure form, blocks on
% waitfor until the user acts, and returns the scaffolding report (or a
% created=false report on cancel). No auto test drives this: it needs a
% display and a human. The scaffolding itself is ngen_scaffold_from_options.
%
% Conveniences (item: GUI polish): the last destination is remembered between
% runs (ngen_newmodule_state) and pre-filled; a status line gives an inline
% validation hint on Preview/Create instead of only a modal; and after a
% successful Create an "Open folder" button reveals the new module in the OS
% file browser (ngen_open_folder).
function result = ngen_newmodule_dialog(defaults)
  ACTION_KEY = '__ngen_newmodule_action__';
  RESULT_KEY = '__ngen_newmodule_result__';
  local_clear_base(ACTION_KEY, RESULT_KEY);

  % Pre-fill the destination with the one remembered from the last run.
  if isempty(defaults.destination)
    defaults.destination = ngen_newmodule_state('get');
  end

  [f, H] = ngen_newmodule_build_form(defaults);

  H.browse.ButtonPushedFcn = @(s, e) local_browse(H.dest);
  H.openfolder.ButtonPushedFcn = @(s, e) local_open(f, H);
  H.preview.ButtonPushedFcn = @(s, e) local_preview(f, H);
  H.cancel.ButtonPushedFcn = @(s, e) local_finish(f, ACTION_KEY, RESULT_KEY, 'cancel', []);
  H.create.ButtonPushedFcn = @(s, e) local_create(f, H, ACTION_KEY, RESULT_KEY);

  waitfor(f);

  action = local_get_base(ACTION_KEY, 'cancel');
  if strcmp(action, 'create')
    result = local_get_base(RESULT_KEY, local_cancel_report());
  else
    result = local_cancel_report();
  end
  local_clear_base(ACTION_KEY, RESULT_KEY);
end
%=============================================================================
function local_browse(destField)
  start = destField.Value;
  if isempty(start)
    start = pwd();
  end
  chosen = uigetdir(start, 'Select the destination folder');
  if ischar(chosen) && ~isempty(chosen) && ~isequal(chosen, 0)
    destField.Value = chosen;
  end
end
%=============================================================================
function raw = local_collect(H)
  raw = struct();
  raw.destination = strtrim(H.dest.Value);
  raw.name = strtrim(H.name.Value);
  raw.title = strtrim(H.title.Value);
  raw.summary = strtrim(H.summary.Value);
  raw.version = strtrim(H.version.Value);
  raw.nelson = strtrim(H.nelson.Value);
  raw.license = H.license.Value;
  raw.kind = H.kind.Value;
  if H.pf_all.Value
    raw.platforms = {'all'};
  else
    plats = {};
    if H.pf_win.Value
      plats{end + 1} = 'windows';
    end
    if H.pf_mac.Value
      plats{end + 1} = 'macos';
    end
    if H.pf_lin.Value
      plats{end + 1} = 'linux';
    end
    raw.platforms = plats;
  end
  raw.keywords = strtrim(H.keywords.Value);
  raw.dependencies = strtrim(H.dependencies.Value);
  raw.author = '';
  raw.force = false;
  raw.i18n = logical(H.i18n.Value);
end
%=============================================================================
function local_preview(f, H)
  raw = local_collect(H);
  try
    o = ngen_newmodule_normalize(raw);
  catch e
    local_status(H, e.message, true);
    return
  end
  moduleDir = [o.destination, '/', o.name];
  isBuiltin = double(strcmp(o.kind, 'builtin'));
  try
    prev = nmm('init', moduleDir, 'module', o.name, 'title', o.title, ...
      'summary', o.summary, 'version', o.version, 'license', o.license, ...
      'nelson', o.nelson, 'platforms', o.platforms, 'keywords', o.keywords, ...
      'dependencies', o.dependencies, 'builtin', isBuiltin, 'dryrun', true);
  catch e
    local_status(H, e.message, true);
    return
  end
  local_status(H, _('Preview ready.'), false);
  uialert(f, jsonprettyprint(jsonencode(prev)), _('module.json preview'));
end
%=============================================================================
function local_create(f, H, ACTION_KEY, RESULT_KEY)
  raw = local_collect(H);
  try
    result = ngen_scaffold_from_options(raw);
  catch e
    local_status(H, e.message, true);
    return
  end
  assignin('base', ACTION_KEY, 'create');
  assignin('base', RESULT_KEY, result);
  % Remember this destination for the next wizard run.
  ngen_newmodule_state('set', fileparts(result.path));
  % Keep the window open so the user can reveal the new module; offer it.
  f.UserData = result.path;
  H.openfolder.Enable = 'on';
  H.preview.Enable = 'off';
  H.create.Enable = 'off';
  H.cancel.Text = _('Close');
  H.cancel.ButtonPushedFcn = @(s, e) local_finish(f, ACTION_KEY, RESULT_KEY, 'create', result);
  local_status(H, [_('Module created at:'), ' ', result.path, '  -  ', ...
    _('load it with'), ' nmm(''load'', ''', result.manifest.module, ''')'], false);
end
%=============================================================================
function local_open(f, H)
  path = f.UserData;
  if isempty(path)
    return
  end
  ok = ngen_open_folder(path);
  if ~ok
    local_status(H, _('Could not open the folder in the file browser.'), true);
  end
end
%=============================================================================
function local_status(H, message, isError)
  H.status.Text = char(message);
  if isError
    H.status.FontColor = [0.70 0.00 0.00];
  else
    H.status.FontColor = [0.00 0.45 0.00];
  end
end
%=============================================================================
function local_finish(f, ACTION_KEY, RESULT_KEY, action, result)
  assignin('base', ACTION_KEY, action);
  if ~isempty(result)
    assignin('base', RESULT_KEY, result);
  end
  delete(f);
end
%=============================================================================
function report = local_cancel_report()
  report = struct();
  report.created = false;
  report.path = '';
  report.manifest = struct();
  report.warnings = {};
end
%=============================================================================
function value = local_get_base(name, default_value)
  if isvar('base', name)
    value = evalin('base', name);
  else
    value = default_value;
  end
end
%=============================================================================
function local_clear_base(varargin)
  for k = 1:numel(varargin)
    if isvar('base', varargin{k})
      evalin('base', ['clear ', varargin{k}]);
    end
  end
end
%=============================================================================
