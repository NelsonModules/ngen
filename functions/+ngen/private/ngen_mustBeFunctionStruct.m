%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen_mustBeFunctionStruct(FUNCTIONS)
%   Validator (usable inside an arguments block) that accepts only a struct (the
%   struct array describing the native functions handed to ngen.gateway). Raises
%   the public ngen:structExpected2 identifier so the module contract is
%   preserved. A dedicated validator is used instead of a `struct` type in the
%   arguments block because a type spec would either coerce or surface a generic
%   identifier.
function ngen_mustBeFunctionStruct(NGEN_FUNCTIONS)
  if ~isstruct(NGEN_FUNCTIONS)
    error('ngen:structExpected2', 'struct expected.');
  end
end
%=============================================================================
