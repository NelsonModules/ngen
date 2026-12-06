%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% V = ngen_namevalue_variables(NGEN_FUNCTION)
%   Return the NAMEVALUE input VARIABLES of a descriptor (a struct array, empty
%   [] when the function declares none), in declaration order. Each is a trailing
%   named option; the layout validation guarantees they follow the fixed
%   positional inputs and are never mixed with a variadic input. Every element is
%   copied verbatim from the VARIABLES array, so they share one homogeneous shape.
function V = ngen_namevalue_variables(NGEN_FUNCTION)
  V = [];
  for k = NGEN_FUNCTION.VARIABLES(:)'
    if strcmp(k.MODE, 'input') && ngen_is_namevalue(k)
      if isempty(V)
        V = k;
      else
        V(end + 1) = k;
      end
    end
  end
end
%=============================================================================
