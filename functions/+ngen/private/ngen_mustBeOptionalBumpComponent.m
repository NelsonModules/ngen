%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen_mustBeOptionalBumpComponent(VALUE)
%   Validator (usable inside an arguments block) for the 'bump' option of
%   ngen.version. Accepts an empty value (no bump) or one of 'major', 'minor',
%   'patch' (case-insensitive). Raises ngen:invalidBump otherwise.
function ngen_mustBeOptionalBumpComponent(VALUE)
  if isempty(VALUE)
    return
  end
  if ~(ischar(VALUE) || isStringScalar(VALUE))
    error('ngen:invalidBumpBumpComponentCharacterVector', 'the bump component must be a character vector or string scalar.');
  end
  if ~any(strcmpi(char(VALUE), {'major', 'minor', 'patch'}))
    error('ngen:invalidBumpBumpComponentMajorMinor', 'the bump component must be ''major'', ''minor'' or ''patch''.');
  end
end
%=============================================================================
