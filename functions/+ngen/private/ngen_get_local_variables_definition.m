%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Emit scratch 'local' VARIABLES the native symbol needs but the caller does not
% see. Table-driven via ngen_type_info:
%   - a class with a count-based factory uses ArrayOf::<factory>(...);
%   - a class without one (logical, complex) falls back to
%     allocateArrayOf(NLS_X, m*n) + owning ArrayOf(NLS_X, Dimensions, ptr).
% An optional VALUE initializes element 0. The historical (accidental) pointer
% spacing is reproduced from info.local_ptr_glue to keep output byte-identical.
function txt = ngen_get_local_variables_definition(NGEN_FUNCTION)
  txt = {'    // LOCAL VARIABLES';
  ''};
  for k = NGEN_FUNCTION.VARIABLES(:)'
    if strcmp(k.MODE, 'local')
      info = ngen_type_info(k.TYPE);
      hasValue = isfield(k, 'VALUE') && ~isempty(k.VALUE);
      if info.is_array
        m = ngen_local_dim(k, 'DIMENSION_M');
        n = ngen_local_dim(k, 'DIMENSION_N');
        if ~isempty(info.matrix_factory)
          txt{end + 1} = ['    ArrayOf ', k.NAME, ' = ArrayOf::', info.matrix_factory, '(', m, ' , ', n, ');'];
          txt{end + 1} = ['    ', info.c_type, info.local_ptr_glue, k.NAME, '_ptr = (', info.c_type, '*)', k.NAME, '.dataPointer();'];
        else
          txt = [txt; ngen_allocate_owning_local(info, k.NAME, m, n)];
        end
      else
        if ~isempty(info.row_factory)
          txt{end + 1} = ['    ArrayOf ', k.NAME, ' = ArrayOf::', info.row_factory, '(1);'];
          txt{end + 1} = ['    ', info.c_type, info.local_ptr_glue, k.NAME, '_ptr = (', info.c_type, '*)', k.NAME, '.dataPointer();'];
        else
          txt = [txt; ngen_allocate_owning_local(info, k.NAME, '1', '1')];
        end
      end
      if hasValue
        txt{end + 1} = ['    ', k.NAME, '_ptr[0] = ', k.VALUE, ';'];
      end
    end
  end
end
%=============================================================================
function s = ngen_local_dim(VARIABLE, field)
  s = '1';
  if isfield(VARIABLE, field) && ~isempty(VARIABLE.(field))
    v = VARIABLE.(field);
    if isnumeric(v)
      s = int2str(v);
    else
      s = v;
    end
  end
end
%=============================================================================
% Generic allocate + owning-wrap scratch buffer for a class with no count-based
% factory (logical, dcomplex, scomplex). The buffer is owned by the ArrayOf.
function lines = ngen_allocate_owning_local(info, NAME, m, n)
  lines = {};
  lines{end + 1} = ['    ', info.c_type, ' *', NAME, '_ptr = (', info.c_type, '*)ArrayOf::allocateArrayOf(', info.nelson_type, ', (indexType)', m, ' * (indexType)', n, ', stringVector(), true);'];
  lines{end + 1} = ['    ArrayOf ', NAME, '(', info.nelson_type, ', Dimensions((indexType)', m, ', (indexType)', n, '), (void*)', NAME, '_ptr);'];
  lines = lines(:);
end
%=============================================================================
