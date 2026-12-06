%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen_mustBeValidName(NAME)
%   Validator (usable inside an arguments block) that accepts only a character
%   vector or string scalar holding a valid identifier ([A-Za-z_][A-Za-z0-9_]*).
%   Raises the public ngen:invalidName identifier so the module contract
%   is preserved.
function ngen_mustBeValidName(NGEN_NAME)
  if ~(ischar(NGEN_NAME) || isStringScalar(NGEN_NAME))
    error('ngen:invalidNameNameCharacterVector', 'NAME must be a character vector.');
  end
  NGEN_NAME = char(NGEN_NAME);
  if isempty(regexp(NGEN_NAME, '^[A-Za-z_][A-Za-z0-9_]*$', 'once'))
    error('ngen:invalidNameNameValidIdentifierZa', 'NAME must be a valid identifier ([A-Za-z_][A-Za-z0-9_]*).');
  end
end
%=============================================================================
