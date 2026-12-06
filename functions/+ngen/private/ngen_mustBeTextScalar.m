%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen_mustBeTextScalar(VALUE)
%   Validator (usable inside an arguments block) that accepts a character vector
%   (including the empty default '') or a string scalar. Used for free-form text
%   options such as 'Output'. Raises ngen:invalidText.
function ngen_mustBeTextScalar(VALUE)
  if ischar(VALUE)
    return
  end
  if isStringScalar(VALUE)
    return
  end
  error('ngen:invalidTextCharacterVectorStringScalar', 'a character vector or string scalar expected.');
end
%=============================================================================
