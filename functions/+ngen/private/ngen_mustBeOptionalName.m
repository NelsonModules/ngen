%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen_mustBeOptionalName(NAME)
%   Validator (usable inside an arguments block) that accepts an empty value
%   (the "not provided" default) or a character vector / string scalar holding
%   a valid identifier ([A-Za-z_][A-Za-z0-9_]*). Used for optional 'Module' and
%   'Namespace' name-value options. Raises ngen:invalidName.
function ngen_mustBeOptionalName(NGEN_NAME)
  if isempty(NGEN_NAME)
    return
  end
  if ~(ischar(NGEN_NAME) || isStringScalar(NGEN_NAME))
    error('ngen:invalidNameNameCharacterVector', 'NAME must be a character vector.');
  end
  NGEN_NAME = char(NGEN_NAME);
  if isempty(NGEN_NAME)
    return
  end
  if isempty(regexp(NGEN_NAME, '^[A-Za-z_][A-Za-z0-9_]*$', 'once'))
    error('ngen:invalidNameNameValidIdentifierZa', 'NAME must be a valid identifier ([A-Za-z_][A-Za-z0-9_]*).');
  end
end
%=============================================================================
