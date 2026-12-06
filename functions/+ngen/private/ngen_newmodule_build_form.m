%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% [f, H] = ngen_newmodule_build_form(DEFAULTS)
%   Build the ngen.newmodule wizard uifigure and its widgets from the DEFAULTS
%   option struct, WITHOUT wiring any callbacks or blocking on waitfor. Returns
%   the figure handle F and a struct H of widget handles. Split out of
%   ngen_newmodule_dialog so the form can be rendered on its own (e.g. saveas to
%   a PNG) to confirm it still builds; the dialog adds the callbacks and the
%   waitfor loop around it.
function [f, H] = ngen_newmodule_build_form(defaults)
  W = 480; HH = 476;
  f = uifigure('Name', 'ngen - new module', 'Position', [200 200 W HH]);
  f.UserData = '';
  lx = 8; lw = 116; fx = 132; fw = 336;
  top = HH - 16 - 24;
  pitch = 34;
  labels = {_('Destination'), _('Module name'), _('Title'), _('Summary'), ...
    _('Version'), _('Nelson range'), _('License'), _('Kind'), _('Platforms'), ...
    _('Keywords'), _('Dependencies')};
  yr = zeros(1, numel(labels));
  for r = 1:numel(labels)
    yr(r) = top - (r - 1) * pitch;
    uilabel(f, 'Text', labels{r}, 'Position', [lx yr(r) lw 22], 'HorizontalAlignment', 'right');
  end
  H = struct();
  H.dest = uieditfield(f, 'Value', defaults.destination, 'Position', [fx yr(1) 240 24]);
  H.browse = uibutton(f, 'Text', _('Browse...'), 'Position', [fx + 248 yr(1) - 2 88 28]);
  H.name = uieditfield(f, 'Value', defaults.name, 'Position', [fx yr(2) fw 24]);
  H.title = uieditfield(f, 'Value', defaults.title, 'Position', [fx yr(3) fw 24]);
  H.summary = uieditfield(f, 'Value', defaults.summary, 'Position', [fx yr(4) fw 24]);
  ver = defaults.version;
  if isempty(ver)
    ver = '1.0.0';
  end
  H.version = uieditfield(f, 'Value', ver, 'Position', [fx yr(5) 120 24]);
  nel = defaults.nelson;
  if isempty(nel)
    nel = '>=2.0.0';
  end
  H.nelson = uieditfield(f, 'Value', nel, 'Position', [fx yr(6) 150 24]);
  H.license = uidropdown(f, 'Items', {'MIT', 'LGPL-3.0-or-later', 'BSD-3-Clause', 'Apache-2.0', 'GPL-3.0-or-later'}, 'Position', [fx yr(7) 236 24]);
  H.kind = uidropdown(f, 'Items', {'macro', 'builtin'}, 'Position', [fx yr(8) 150 24]);
  H.i18n = uicheckbox(f, 'Text', _('Localizable (i18n)'), 'Position', [fx + 160 yr(8) 176 22]);
  H.pf_all = uicheckbox(f, 'Text', 'all', 'Value', true, 'Position', [fx yr(9) 52 22]);
  H.pf_win = uicheckbox(f, 'Text', 'windows', 'Position', [fx + 56 yr(9) 82 22]);
  H.pf_mac = uicheckbox(f, 'Text', 'macos', 'Position', [fx + 146 yr(9) 74 22]);
  H.pf_lin = uicheckbox(f, 'Text', 'linux', 'Position', [fx + 226 yr(9) 66 22]);
  H.keywords = uieditfield(f, 'Value', '', 'Position', [fx yr(10) fw 24]);
  H.dependencies = uieditfield(f, 'Value', '', 'Position', [fx yr(11) fw 24]);

  % Inline status / validation-hint line (between the fields and the buttons).
  H.status = uilabel(f, 'Text', '', 'Position', [lx 52 W - 2 * lx 22], 'HorizontalAlignment', 'left');

  by = 18;
  H.openfolder = uibutton(f, 'Text', _('Open folder'), 'Position', [lx by 120 30], 'Enable', 'off');
  H.preview = uibutton(f, 'Text', _('Preview'), 'Position', [W - 3 * 94 - 8 by 90 30]);
  H.cancel = uibutton(f, 'Text', _('Cancel'), 'Position', [W - 2 * 94 - 8 by 90 30]);
  H.create = uibutton(f, 'Text', _('Create'), 'Position', [W - 1 * 94 - 8 by 90 30]);
end
%=============================================================================
