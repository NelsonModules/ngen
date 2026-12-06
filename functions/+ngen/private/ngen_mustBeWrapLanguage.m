%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen_mustBeWrapLanguage(LANGUAGE)
%   Validator (usable inside an arguments block) for ngen.wrap's 'Language'
%   routing hint: accepts only 'auto' (the default), 'c' or 'cpp' (a character
%   vector or string scalar, case-insensitive). Raises the public
%   ngen:invalidLanguage identifier otherwise.
function ngen_mustBeWrapLanguage(NGEN_LANGUAGE)
  if ~(ischar(NGEN_LANGUAGE) || isStringScalar(NGEN_LANGUAGE))
    error('ngen:invalidLanguage', 'Language must be ''auto'', ''c'' or ''cpp''.');
  end
  value = lower(char(NGEN_LANGUAGE));
  if ~any(strcmp(value, {'auto', 'c', 'cpp'}))
    error('ngen:invalidLanguage', 'Language must be ''auto'', ''c'' or ''cpp''.');
  end
end
%=============================================================================
