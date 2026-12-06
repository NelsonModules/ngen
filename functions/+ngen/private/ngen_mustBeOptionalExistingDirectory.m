%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen_mustBeOptionalExistingDirectory(VALUE)
%   Validator (usable inside an arguments block): accepts an empty value (the
%   "unset" default) or an existing directory path. Delegates to
%   ngen_mustBeExistingDirectory for the non-empty case. Raises
%   ngen:existingDirectoryExpected.
function ngen_mustBeOptionalExistingDirectory(VALUE)
  if isempty(VALUE)
    return
  end
  ngen_mustBeExistingDirectory(VALUE);
end
%=============================================================================
