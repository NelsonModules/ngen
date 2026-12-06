%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% s = ngen_typemap_to_struct(TYPEMAP)
%   Normalize a user Typemap source into a SCALAR struct whose field names are C
%   base-type spellings (typedef/stdint/struct/opaque names, valid identifiers)
%   and whose values are the target ngen TYPE or a marker ('opaque' / 'skip').
%
%   TYPEMAP may be:
%     - [] / '' / an empty value  -> an empty struct (no user override),
%     - a scalar struct           -> returned as-is,
%     - a char/string path to a .json file -> decoded with jsondecode.
%
%   Only the container shape is normalized here; ngen_normalize_typemap validates
%   the individual target values.
function s = ngen_typemap_to_struct(TYPEMAP)
  s = struct();
  if isempty(TYPEMAP) && ~isstruct(TYPEMAP)
    return
  end
  if isstruct(TYPEMAP)
    if isscalar(TYPEMAP)
      s = TYPEMAP;
    elseif isempty(TYPEMAP)
      s = struct();
    else
      error('ngen:invalidTypemapTypemapStructScalar', 'a Typemap struct must be scalar.');
    end
    return
  end
  if ischar(TYPEMAP) || isStringScalar(TYPEMAP)
    p = char(TYPEMAP);
    if ~isfile(p)
      error('ngen:existingFileExpectedTypemapJsonFileNot', 'Typemap JSON file not found: %s', p);
    end
    decoded = jsondecode(p, '-file');
    if ~isstruct(decoded) || ~isscalar(decoded)
      error('ngen:invalidTypemapTypemapJsonFileDecode', 'a Typemap JSON file must decode to a single object.');
    end
    s = decoded;
    return
  end
  error('ngen:invalidTypemapTypemapStructPathJson', 'Typemap must be a struct or a path to a JSON file.');
end
%=============================================================================
