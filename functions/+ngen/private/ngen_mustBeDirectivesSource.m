%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen_mustBeDirectivesSource(VALUE)
%   Validator (usable in an arguments block) for the 'Directives' option: an
%   empty value ([] / '' - unset), a struct (the directive set), or a char/string
%   path to a JSON file. Raises ngen:invalidDirective otherwise.
function ngen_mustBeDirectivesSource(VALUE)
  if isempty(VALUE) && ~isstruct(VALUE)
    return
  end
  if isstruct(VALUE)
    return
  end
  if ischar(VALUE) || isStringScalar(VALUE)
    return
  end
  error('ngen:invalidDirectiveDirectivesStructPathJson', 'Directives must be a struct or a path to a JSON file.');
end
%=============================================================================
