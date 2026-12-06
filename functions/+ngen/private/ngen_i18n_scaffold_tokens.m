%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% [names, values] = ngen_i18n_scaffold_tokens(NAME, ENABLED)
%   Build the render tokens that inject the opt-in i18n register / unregister
%   blocks into a scaffolded module's etc/startup.m / etc/finish.m:
%     @NGEN_I18N_STARTUP@  appended after the addpath line of etc/startup.m.
%     @NGEN_I18N_FINISH@   prepended before the rmpath line of etc/finish.m.
%   When ENABLED is false both tokens expand to '' so the generated files stay
%   byte-identical to previous ngen versions. When true they expand to a block,
%   guarded by isdir(.../locale), that calls i18nHelpers('register'/'unregister')
%   so the module's own "<name>:*" error/warning templates and _()/_W() strings
%   can be localized once its locale catalogs exist (see ngen.i18n).
%
%   The module NAME is inlined into the block text here (not left as a
%   @NGEN_NAME@ token), so the substitution is order-independent: these tokens
%   may be rendered before or after @NGEN_NAME@ without leaving a residual token.
function [names, values] = ngen_i18n_scaffold_tokens(name, enabled)
  names = {'@NGEN_I18N_STARTUP@', '@NGEN_I18N_FINISH@'};
  if ~logical(enabled)
    values = {'', ''};
    return
  end
  name = char(name);
  nl = char(10);
  startupBlock = [nl, ...
    'if isdir([modulepath(''', name, '''), ''/locale''])', nl, ...
    '  [status, message] = i18nHelpers(''register'', ''', name, ''', modulepath(''', name, '''));', nl, ...
    '  if ~status', nl, ...
    '    warning(message);', nl, ...
    '  end', nl, ...
    'end'];
  finishBlock = ['if isdir([modulepath(''', name, '''), ''/locale''])', nl, ...
    '  [status, message] = i18nHelpers(''unregister'', ''', name, ''');', nl, ...
    '  if ~status', nl, ...
    '    warning(message);', nl, ...
    '  end', nl, ...
    'end', nl];
  values = {startupBlock, finishBlock};
end
%=============================================================================
