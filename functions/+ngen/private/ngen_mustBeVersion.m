%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen_mustBeVersion(VALUE)
%   Validator (usable inside an arguments block) for the 'Version' option.
%   Accepts an empty value (the default, resolved to '1.0.0') or a character
%   vector / string scalar shaped like a version: it must start with a digit and
%   contain only digits, letters and the characters '.', '+' and '-' (so
%   '1.0.0', '2.1', '1.0.0-beta' are valid). Raises ngen:invalidVersion.
function ngen_mustBeVersion(VALUE)
  if isempty(VALUE)
    return
  end
  if ~(ischar(VALUE) || isStringScalar(VALUE))
    error('ngen:invalidVersionVersionCharacterVectorString', 'VERSION must be a character vector or string scalar.');
  end
  VALUE = char(VALUE);
  if isempty(regexp(VALUE, '^[0-9][0-9A-Za-z.+-]*$', 'once'))
    error('ngen:invalidVersionVersionStartDigitE', 'VERSION must start with a digit (e.g. ''1.0.0'').');
  end
end
%=============================================================================
