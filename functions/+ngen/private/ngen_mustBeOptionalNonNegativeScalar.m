%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen_mustBeOptionalNonNegativeScalar(VALUE)
%   Validator (usable inside an arguments block) that accepts an empty value (the
%   "not provided" default) or a real, finite, non-negative integer scalar. Used
%   for the optional 'Nargin' option of ngen.pywrap / ngen.juliawrap. Raises
%   ngen:invalidValue.
function ngen_mustBeOptionalNonNegativeScalar(VALUE)
  if isempty(VALUE)
    return
  end
  if ~(isnumeric(VALUE) && isscalar(VALUE) && isreal(VALUE) && isfinite(VALUE) ...
      && VALUE >= 0 && VALUE == floor(VALUE))
    error('ngen:invalidValue', 'the value must be a non-negative integer scalar (or empty for variadic).');
  end
end
%=============================================================================
