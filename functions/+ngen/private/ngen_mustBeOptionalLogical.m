%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen_mustBeOptionalLogical(VALUE)
%   Validator (usable inside an arguments block) for a tri-state option: accepts
%   an empty value ([] meaning "auto / unset") or a numeric/logical scalar.
%   Used by ngen.wrap's 'ObjectApi' option, where [] means "auto-detect".
%   Raises the public ngen:invalidOption identifier otherwise.
function ngen_mustBeOptionalLogical(NGEN_VALUE)
  if isempty(NGEN_VALUE)
    return
  end
  if ~(isscalar(NGEN_VALUE) && (islogical(NGEN_VALUE) || isnumeric(NGEN_VALUE)))
    error('ngen:invalidOption', 'ObjectApi must be empty (auto) or a logical scalar.');
  end
end
%=============================================================================
