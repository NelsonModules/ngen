%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen_mustBeSpdxLicense(VALUE)
%   Validator (usable inside an arguments block) for the 'License' option.
%   Accepts an empty value (the default, resolved to 'LGPL-3.0-or-later') or a
%   character vector / string scalar shaped like an SPDX license identifier
%   (e.g. 'MIT', 'Apache-2.0', 'BSD-3-Clause', 'LGPL-3.0-or-later'): letters,
%   digits and the characters '.', '+' and '-', no spaces. Raises
%   ngen:invalidLicense.
function ngen_mustBeSpdxLicense(VALUE)
  if isempty(VALUE)
    return
  end
  if ~(ischar(VALUE) || isStringScalar(VALUE))
    error('ngen:invalidLicenseLicenseCharacterVectorString', 'LICENSE must be a character vector or string scalar.');
  end
  VALUE = char(VALUE);
  if isempty(regexp(VALUE, '^[A-Za-z0-9][A-Za-z0-9.+-]*$', 'once'))
    error('ngen:invalidLicenseLicenseSpdxIdentifierE', 'LICENSE must be an SPDX identifier (e.g. ''MIT'', ''LGPL-3.0-or-later'').');
  end
end
%=============================================================================
