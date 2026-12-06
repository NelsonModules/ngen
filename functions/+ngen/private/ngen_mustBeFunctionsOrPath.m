%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen_mustBeFunctionsOrPath(FUNCTIONS)
%   Validator (usable inside an arguments block) for the first argument of
%   ngen.gateway. It accepts either:
%     - a struct (array) describing the native functions (the classic form;
%       its shape is validated in the body), or
%     - a character vector / string scalar pointing at an existing .json
%       descriptor file OR a directory of .json descriptor files (batch form).
%   The struct case preserves the historical ngen:structExpected2
%   contract; a path that does not exist raises
%   ngen:descriptorPathNotFound.
function ngen_mustBeFunctionsOrPath(NGEN_FUNCTIONS)
  if isstruct(NGEN_FUNCTIONS)
    return
  end
  if ~(ischar(NGEN_FUNCTIONS) || isStringScalar(NGEN_FUNCTIONS))
    error('ngen:structExpected2', 'struct expected.');
  end
  p = char(NGEN_FUNCTIONS);
  if ~isfile(p) && ~isdir(p)
    error('ngen:descriptorPathNotFound', 'descriptor path not found: %s', p);
  end
end
%=============================================================================
