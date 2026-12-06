%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% v = ngen_variadic_output_variable(NGEN_FUNCTION)
%   Return the single VARIADIC output VARIABLE (varargout) of a descriptor, or []
%   when the function declares none. A variadic output is a MODE 'output'
%   VARIABLE with the VARIADIC flag set; the layout validation guarantees at most
%   one and that it is the last positional output.
function v = ngen_variadic_output_variable(NGEN_FUNCTION)
  v = [];
  for k = NGEN_FUNCTION.VARIABLES(:)'
    if strcmp(k.MODE, 'output') && ngen_is_variadic(k)
      v = k;
      return
    end
  end
end
%=============================================================================
