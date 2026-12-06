%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% [idx, name] = ngen_byval_return_variable(NGEN_FUNCTION)
%   For a 'byval' function, locate the single scalar (non-array) 'output'
%   VARIABLE that receives the native symbol's return value. This is the output
%   ngen.fromheader synthesizes from a non-void C return. Array outputs and
%   in_out variables stay pointer arguments and are NOT return targets.
%
%   A struct output filled through a pointer ('Config*') is NOT a return target
%   (the native return is void); only a struct returned BY VALUE (STRUCT.PASS
%   'value') is captured as the return.
%
%   Returns the 1-based VARIABLES index and the variable NAME, or 0 / '' when
%   the byval function has no scalar output (a void native return).
function [idx, name] = ngen_byval_return_variable(NGEN_FUNCTION)
  idx = 0;
  name = '';
  for k = 1:numel(NGEN_FUNCTION.VARIABLES)
    v = NGEN_FUNCTION.VARIABLES(k);
    if strcmp(v.MODE, 'output')
      if ngen_is_variadic(v)
        % A variadic output (varargout) is a native buffer argument, never the
        % by-value return target.
        continue
      end
      info = ngen_type_info(v.TYPE);
      if info.is_struct
        % Only a by-value struct return is the native return value; a
        % pointer-filled struct output stays a pointer argument.
        if strcmp(ngen_struct_desc(v).PASS, 'value')
          idx = k;
          name = v.NAME;
          return
        end
        continue
      end
      if ~info.is_array
        idx = k;
        name = v.NAME;
        return
      end
    end
  end
end
%=============================================================================
