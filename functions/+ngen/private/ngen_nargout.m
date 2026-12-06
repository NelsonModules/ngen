%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% n counts the FIXED (non-variadic) outputs: the count captured in the gateway
% table for a non-variadic function and the number of fixed outputs preceding a
% trailing VARIADIC output (varargout), which is excluded here. A descriptor
% with no VARIADIC field counts exactly as before (byte-identical output).
function n = ngen_nargout(NGEN_FUNCTION)
  n = 0;
  for k = NGEN_FUNCTION.VARIABLES(:)'
    if (strcmp(k.MODE, 'output') || strcmp(k.MODE, 'in_out')) && ~ngen_is_variadic(k)
      n = n + 1;
    end
  end
end
%=============================================================================
