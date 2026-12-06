%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen_mustBeExistingFile(HEADERPATH)
%   Validator (usable inside an arguments block) that accepts only a character
%   vector or string scalar pointing at an existing file. Raises the public
%   ngen:existingFileExpected identifier so ngen.fromheader has a stable
%   contract.
function ngen_mustBeExistingFile(HEADERPATH)
  if ~(ischar(HEADERPATH) || isStringScalar(HEADERPATH))
    error('ngen:existingFileExpectedExistingFileExpected', 'an existing file expected.');
  end
  HEADERPATH = char(HEADERPATH);
  if ~isfile(HEADERPATH)
    error('ngen:existingFileExpectedExistingFileExpected', 'an existing file expected.');
  end
end
%=============================================================================
