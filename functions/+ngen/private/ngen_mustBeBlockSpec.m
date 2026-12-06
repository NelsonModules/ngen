%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen_mustBeBlockSpec(SPEC)
%   Validator (usable inside an arguments block) for the 'Blocks' option of
%   ngen.blocklib. Accepts: an empty value (no specification -> default single
%   sample block), a struct or struct array (one block spec per element), or a
%   character vector / string scalar naming a JSON file that holds an array of
%   block specs. Raises ngen:invalidBlockSpec otherwise. The detailed
%   per-field validation is done later by ngen_parse_block_specs.
function ngen_mustBeBlockSpec(NGEN_SPEC)
  if isempty(NGEN_SPEC)
    return
  end
  if isstruct(NGEN_SPEC)
    return
  end
  if ischar(NGEN_SPEC) || (isstring(NGEN_SPEC) && isscalar(NGEN_SPEC))
    return
  end
  error('ngen:invalidBlockSpecBlocksStructArrayBlock', 'Blocks must be a struct array of block specs or a JSON file path.');
end
%=============================================================================
