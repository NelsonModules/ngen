%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen_mustBeValidFunctionDefinitions(FUNCTIONS)
%   Validator (usable inside an arguments block) that checks every element of
%   the FUNCTIONS struct array with ngen_check_struct_function. Raises the public
%   ngen:invalidFunctionDefinition identifier so the module contract is
%   preserved. Assumes FUNCTIONS is already known to be a struct (validated
%   earlier by ngen_mustBeFunctionStruct).
function ngen_mustBeValidFunctionDefinitions(NGEN_FUNCTIONS)
  for k = 1:length(NGEN_FUNCTIONS)
    if ~ngen_check_struct_function(NGEN_FUNCTIONS(k))
      error('ngen:invalidFunctionDefinition', 'Invalid ngen function definition.');
    end
  end
end
%=============================================================================
