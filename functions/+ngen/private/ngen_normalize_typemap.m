%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% tm = ngen_normalize_typemap(TYPEMAPSTRUCT)
%   Validate a key->value typemap struct (as produced by ngen_typemap_to_struct /
%   ngen_merge_typemap_structs) into a struct array {KEY, VALUE} the resolver
%   consumes. KEY is a C base-type spelling (a typedef/stdint/struct/opaque name),
%   VALUE is either a supported ngen TYPE (see ngen_supported_types) or a marker
%   'opaque' / 'skip' (a type with no ngen binding, so a function that uses it is
%   stubbed rather than mis-bound).
%
%   A user typemap here maps a TYPE NAME to an ngen TYPE (or a marker); it is NOT
%   arbitrary C marshalling code. Custom per-type marshalling is a future
%   extension.
%
%   An unusable value raises ngen:invalidTypemap (a configuration error is
%   surfaced immediately, unlike a directive that references an unknown symbol).
function tm = ngen_normalize_typemap(TYPEMAPSTRUCT)
  tm = struct('KEY', {}, 'VALUE', {});
  if ~isstruct(TYPEMAPSTRUCT) || ~isscalar(TYPEMAPSTRUCT)
    return
  end
  keys = fieldnames(TYPEMAPSTRUCT);
  supported = ngen_supported_types();
  markers = {'opaque', 'skip'};
  for k = 1:numel(keys)
    key = keys{k};
    val = TYPEMAPSTRUCT.(key);
    if isStringScalar(val)
      val = char(val);
    end
    if ~ischar(val) || isempty(val)
      error('ngen:invalidTypemapTypemapValueSNgen', 'typemap value for ''%s'' must be an ngen TYPE or a marker (opaque/skip).', key);
    end
    if ~any(strcmp(val, supported)) && ~any(strcmp(val, markers))
      error('ngen:invalidTypemapTypemapValueSS', 'typemap value ''%s'' for ''%s'' is not an ngen TYPE or a marker (opaque/skip).', val, key);
    end
    tm(end + 1) = struct('KEY', key, 'VALUE', val);
  end
end
%=============================================================================
