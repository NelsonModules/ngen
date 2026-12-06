%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen_mustBeKind(KIND)
%   Validator (usable inside an arguments block) that accepts only the
%   case-insensitive profile names 'macro' or 'builtin'. Raises the public
%   ngen:invalidKind identifier so the module contract is preserved.
%   A dedicated validator is used instead of mustBeMember because mustBeMember
%   would surface a generic Nelson:validators:* identifier.
function ngen_mustBeKind(NGEN_KIND)
  if ~(ischar(NGEN_KIND) || isStringScalar(NGEN_KIND)) || ~any(strcmpi(char(NGEN_KIND), {'macro', 'builtin'}))
    error('ngen:invalidKind', 'Kind must be ''macro'' or ''builtin''.');
  end
end
%=============================================================================
