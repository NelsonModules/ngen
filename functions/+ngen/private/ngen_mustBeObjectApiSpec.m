%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen_mustBeObjectApiSpec(VALUE)
%   Validator (usable in an arguments block) for the 'ObjectApi' option of
%   ngen.extension: a logical / numeric scalar (enable or disable the object-API
%   facade), or a struct carrying the detection overrides (its presence enables
%   the facade). Raises ngen:invalidObjectApi otherwise.
function ngen_mustBeObjectApiSpec(VALUE)
  if isstruct(VALUE)
    return
  end
  if (islogical(VALUE) || isnumeric(VALUE)) && isscalar(VALUE)
    return
  end
  error('ngen:invalidObjectApi', 'ObjectApi must be a logical scalar or a struct of overrides.');
end
%=============================================================================
