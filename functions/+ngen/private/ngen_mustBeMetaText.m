%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen_mustBeMetaText(VALUE)
%   Validator (usable inside an arguments block) for the free-form 'Author' and
%   'Description' metadata options. Accepts an empty value (the "unset" default)
%   or a character vector / string scalar. Because the value is embedded verbatim
%   into a JSON manifest, a double quote, backslash or control character (which
%   would need escaping) is rejected. Raises ngen:invalidText.
function ngen_mustBeMetaText(VALUE)
  if isempty(VALUE)
    return
  end
  if ~(ischar(VALUE) || isStringScalar(VALUE))
    error('ngen:invalidTextCharacterVectorStringScalar', 'a character vector or string scalar expected.');
  end
  VALUE = char(VALUE);
  if any(VALUE == '"') || any(VALUE == '\') || any(VALUE < 32)
    error('ngen:invalidTextTextNotContainDouble', 'text must not contain a double quote, a backslash or a control character.');
  end
end
%=============================================================================
