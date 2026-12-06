%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% dims = ngen_get_dimensions_as_strings(VARIABLE)
%   Return the N-D dimension expressions of VARIABLE.DIMENSIONS as a cellstr, one
%   entry per dimension. DIMENSIONS is the N-D counterpart of the 2-D
%   DIMENSION_M / DIMENSION_N pair: a cell array or numeric vector (length >= 1)
%   whose entries are either an integer (emitted as a literal) or a text
%   expression (a local-variable dereference such as '*M_ptr', emitted verbatim,
%   exactly like ngen_get_dimension_m_as_string does for the 2-D case).
function dims = ngen_get_dimensions_as_strings(VARIABLE)
  D = VARIABLE.DIMENSIONS;
  dims = {};
  if iscell(D)
    for k = 1:numel(D)
      dims{end + 1} = ngen_one_dimension_string(D{k});
    end
  elseif isnumeric(D)
    for k = 1:numel(D)
      dims{end + 1} = int2str(D(k));
    end
  else
    % a bare char/string scalar is a single dimension expression.
    dims{end + 1} = ngen_resolve_count_of(char(D));
  end
end
%=============================================================================
function s = ngen_one_dimension_string(v)
  if isnumeric(v)
    s = int2str(v);
  else
    s = ngen_resolve_count_of(char(v));
  end
end
%=============================================================================
