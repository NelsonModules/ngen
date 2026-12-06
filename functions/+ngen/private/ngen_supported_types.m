%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% names = ngen_supported_types()
%   The full set of TYPE tokens ngen.gateway accepts: every scalar class plus
%   its '_array' (m-by-n) variant, where meaningful. 'character' has no array
%   variant (char matrices need a transcode helper, out of scope this phase).
%   'opaque' (an opaque handle carried as a uint64 scalar) has no array variant
%   either. 'struct' (a transparent C struct of flat scalar fields mapped to a
%   Nelson struct, marshalled field-by-field) has no array variant either; its
%   shape is carried on the VARIABLE's STRUCT descriptor, not in the type token.
%   Keep in sync with ngen_type_info / ngen_base_type_info.
function names = ngen_supported_types()
  scalars = {'character', 'double', 'single', 'logical', ...
    'int8', 'int16', 'int32', 'int64', 'uint8', 'uint16', 'uint32', 'uint64', ...
    'integer', 'dcomplex', 'scomplex', 'opaque', 'struct'};
  noArray = {'character', 'opaque', 'struct'};
  names = scalars;
  for k = 1:numel(scalars)
    if ~any(strcmp(scalars{k}, noArray))
      names{end + 1} = [scalars{k}, '_array'];
    end
  end
end
%=============================================================================
