%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen_mustBeExistingDirectory2(DESTINATION)
%   Validator (usable inside an arguments block) that accepts only a character
%   vector or string scalar pointing at an existing directory. Raises the public
%   ngen:existingDirectoryExpected2 identifier used by ngen.gateway for
%   its second argument so the module contract is preserved.
function ngen_mustBeExistingDirectory2(NGEN_DESTINATION)
  if ~(ischar(NGEN_DESTINATION) || isStringScalar(NGEN_DESTINATION))
    error('ngen:existingDirectoryExpected2', 'an existing directory expected.');
  end
  NGEN_DESTINATION = char(NGEN_DESTINATION);
  if ~isdir(NGEN_DESTINATION)
    error('ngen:existingDirectoryExpected2', 'an existing directory expected.');
  end
end
%=============================================================================
