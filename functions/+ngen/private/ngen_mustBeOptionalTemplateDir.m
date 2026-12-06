%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen_mustBeOptionalTemplateDir(VALUE)
%   Validator (usable inside an arguments block) for the 'TemplateDir' option:
%   accepts the empty default ('' / "") meaning "use the embedded templates", or
%   a character vector / string scalar pointing at an existing directory. Raises
%   ngen:existingDirectoryExpected otherwise.
function ngen_mustBeOptionalTemplateDir(VALUE)
  if ~(ischar(VALUE) || isStringScalar(VALUE))
    error('ngen:existingDirectoryExpected', 'an existing directory expected.');
  end
  VALUE = char(VALUE);
  if isempty(VALUE)
    return
  end
  if ~isdir(VALUE)
    error('ngen:existingDirectoryExpected', 'an existing directory expected.');
  end
end
%=============================================================================
