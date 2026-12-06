%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% n counts the FIXED (non-variadic) positional inputs: the lower bound of the
% argIn range and the gateway-table nargin for a non-variadic function. A
% trailing VARIADIC input (varargin) is excluded here; the emitter adds the
% unbounded range separately. A descriptor with no VARIADIC field counts exactly
% as before, keeping the generated output byte-identical.
function n = ngen_nargin(NGEN_FUNCTION)
  n = 0;
  for k = NGEN_FUNCTION.VARIABLES(:)'
    if (strcmp(k.MODE, 'input') || strcmp(k.MODE, 'in_out')) && ~ngen_is_variadic(k) ...
        && ~ngen_is_namevalue(k) && ~ngen_is_inferred_dimension(k)
      n = n + 1;
    end
  end
end
%=============================================================================
