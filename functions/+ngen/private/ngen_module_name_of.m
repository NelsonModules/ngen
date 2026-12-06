%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% name = ngen_module_name_of(MODULEDIR)
%   Return the module/plugin short name, i.e. the last path component of
%   MODULEDIR (the @NGEN_NAME@ chosen at scaffold time). Robust to a trailing
%   slash.
function name = ngen_module_name_of(moduleDir)
  p = ngen_fwd_slash(moduleDir);
  while length(p) > 1 && strcmp(p(end), '/')
    p = p(1:end-1);
  end
  pos = strfind(p, '/');
  if isempty(pos)
    name = p;
  else
    name = p(pos(end)+1:end);
  end
end
%=============================================================================
