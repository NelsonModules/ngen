%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
function txt = ngen_check_dimensions_input_variables_definition(NGEN_FUNCTION)
  txt = {'    // CHECK INPUT VARIABLES DIMENSIONS';
  ''};
  n = 0;
  for k = NGEN_FUNCTION.VARIABLES(:)'
    NO_DIMENSIONS_CHECK = false;
    if isfield(k, 'NO_DIMENSIONS_CHECK')
      if isempty(k.NO_DIMENSIONS_CHECK)
        NO_DIMENSIONS_CHECK = false;
      else
        if k.NO_DIMENSIONS_CHECK == true
          NO_DIMENSIONS_CHECK = true;
        end
      end
    end
    if (strcmp(k.MODE, 'in_out') || strcmp(k.MODE, 'input')) && ngen_is_variadic(k)
      % A variadic input is checked element-by-element inside its own collect
      % loop and consumes no fixed positional slot, so it is skipped here.
      continue
    end
    if (strcmp(k.MODE, 'in_out') || strcmp(k.MODE, 'input')) && (ngen_is_namevalue(k) || ngen_is_inferred_dimension(k))
      % A name-value option is type-checked in its normalization loop, and an
      % inferred-dimension length is a generated local; neither consumes a fixed
      % positional slot, so both are skipped here (no argIn index advance).
      continue
    end
    if strcmp(k.MODE, 'in_out') || strcmp(k.MODE, 'input')
      info = ngen_type_info(k.TYPE);
      if ~info.is_array
        if NO_DIMENSIONS_CHECK == false
          txt{end + 1} = ['    ', 'if (!dims', k.NAME, '.isScalar())'];
          txt{end + 1} = ['    {'];
          txt{end + 1} = ['        Error(formatI18nMessage(_W("Input argument #%d: scalar expected."), ', int2str(n + 1),'));'];
          txt{end + 1} = ['    }'];
        else
          txt{end + 1} = ['    ', '// DIMENSIONS NOT CHECKED FOR #', int2str(n + 1), ' ', k.NAME];
        end
      end
      if info.is_array
        hasND = isfield(k, 'DIMENSIONS') && ~isempty(k.DIMENSIONS);
        hasDimensions = hasND || (isfield(k, 'DIMENSION_M') && isfield(k, 'DIMENSION_N') && ~isempty(k.DIMENSION_M) && ~isempty(k.DIMENSION_N));
        if hasDimensions
          if NO_DIMENSIONS_CHECK == false
            if hasND
              % N-D expected shape from an N-dimensional Dimensions object.
              txt{end + 1} = ['    Dimensions dims', k.NAME, '_expected({', ngen_nd_expected_vector(k), '});'];
            else
              txt{end + 1} = ['    Dimensions dims', k.NAME, '_expected(', ngen_get_dimension_m_as_string(k), ', ', ngen_get_dimension_n_as_string(k), ');'];
            end
            txt{end + 1} = ['    ', 'if (!dims', k.NAME, '.equals(dims', k.NAME, '_expected))'];
            txt{end + 1} = ['    {'];
            txt{end + 1} = ['        Error(formatI18nMessage(_("Input argument #%d: wrong size."), ', int2str(n + 1), ') + " " + dims', k.NAME,'_expected.toString() + " " + "expected" + ".");'];
            txt{end + 1} = ['    }'];
          else
            txt{end + 1} = ['    ', '// DIMENSIONS NOT CHECKED FOR #', int2str(n + 1), ' ', k.NAME];
          end
        end
      end
      n = n + 1;
    end
  end
end
%=============================================================================
% "(indexType)d0, (indexType)d1, ..." for the expected N-D Dimensions ctor.
function s = ngen_nd_expected_vector(VARIABLE)
  dimStrings = ngen_get_dimensions_as_strings(VARIABLE);
  parts = cell(1, numel(dimStrings));
  for k = 1:numel(dimStrings)
    parts{k} = ['(indexType)', dimStrings{k}];
  end
  s = strjoin(parts, ', ');
end
%=============================================================================
