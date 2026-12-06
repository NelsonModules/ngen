%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Return generic, path-light suggestions for loading a freshly scaffolded
% module. The path-free form (nmm load by name) is offered first; the direct
% loader run is the local fallback. Returns a cellstr, one line per suggestion.
function lines = ngen_load_hint(moduleDir, moduleName)
  moduleDir = ngen_fwd_slash(char(moduleDir));
  moduleName = char(moduleName);
  lines = { ...
    [_('To load it by name (once installed):'), ' ', 'nmm(''install'', ''', moduleDir, '''); nmm(''load'', ''', moduleName, ''')'], ...
    [_('Or load the local clone directly:'), ' ', 'run([''', moduleDir, ''', ''/loader.m''])'] ...
  };
end
%=============================================================================
