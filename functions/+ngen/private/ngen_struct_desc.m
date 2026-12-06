%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% S = ngen_struct_desc(VARIABLE)
%   Return the normalized record descriptor of a transparent-struct VARIABLE
%   (TYPE 'struct'), with defaults filled: S.NAME (C record spelling), S.KIND
%   ('struct' by default, or 'union'), S.PASS ('pointer' by default, or 'value')
%   and S.FIELDS (a normalized struct array of fields, in declaration order).
%
%   Each normalized field carries FKIND and the marshalling facts for that kind:
%     'scalar' : a flat scalar field (double, single, logical, int8..int64,
%                uint8..uint64). TYPE, CTYPE, GETTER, CTOR, NELSON_TYPE set.
%     'array'  : a fixed-size scalar array field 'T v[N]'. Same scalar facts plus
%                LENGTH (N, a compile-time positive integer). Bound to a Nelson
%                field holding an N-element row vector. Multi-dimensional arrays
%                ('T v[N][M]') are OUT OF SCOPE.
%     'record' : a nested struct/union field. RECORD holds the normalized nested
%                descriptor (recursively), CTYPE is the nested record spelling.
%
%   Transparent record binding marshals a C struct/union of scalar, fixed-size
%   scalar-array and nested-record fields to/from a Nelson scalar struct, field by
%   field. A union exposes ALL its members as Nelson fields (overlapping storage:
%   only one member is meaningful at a time - see the gateway help caveat).
%
%   OUT OF SCOPE (rejected with ngen:invalidStruct): bitfields, pointers
%   in a struct, flexible array members, arrays-of-struct and multi-dimensional
%   array fields, and complex / character fields.
%
%   Raises ngen:invalidStruct when the descriptor is missing or malformed.
function S = ngen_struct_desc(VARIABLE)
  if ~isfield(VARIABLE, 'STRUCT') || isempty(VARIABLE.STRUCT) || ~isstruct(VARIABLE.STRUCT)
    error('ngen:invalidStructStructVariableRequiresStruct', 'A struct VARIABLE requires a STRUCT descriptor (NAME + FIELDS).');
  end
  S = ngen_normalize_record(VARIABLE.STRUCT, {});
end
%=============================================================================
% Normalize one raw record descriptor (NAME + FIELDS [+ KIND, PASS]) into the
% canonical form used by the emitters. SEENPATH is the stack of record NAMEs on
% the current nesting path, so a by-value cycle (an impossible-to-size C record)
% is rejected instead of recursing forever.
function S = ngen_normalize_record(raw, seenPath)
  if ~isstruct(raw)
    error('ngen:invalidStructStructFieldDescriptorStruct', 'A struct field descriptor must be a struct.');
  end
  if ~isfield(raw, 'NAME') || ~ischar(raw.NAME) || isempty(regexp(raw.NAME, '^[A-Za-z_][A-Za-z0-9_]*$', 'once'))
    error('ngen:invalidStructStructNameValidC', 'STRUCT.NAME must be a valid C struct identifier.');
  end
  if any(strcmp(seenPath, raw.NAME))
    error('ngen:invalidStructRecordCannotContainItself', 'A record cannot contain itself by value (recursive struct).');
  end
  if ~isfield(raw, 'FIELDS') || ~isstruct(raw.FIELDS) || isempty(raw.FIELDS)
    error('ngen:invalidStructStructFieldsNonEmpty', 'STRUCT.FIELDS must be a non-empty struct array of {NAME, TYPE}.');
  end
  S = struct();
  S.NAME = raw.NAME;
  S.KIND = 'struct';
  if isfield(raw, 'KIND') && ~isempty(raw.KIND)
    if ~ischar(raw.KIND) || ~any(strcmp(raw.KIND, {'struct', 'union'}))
      error('ngen:invalidStructStructKindStructUnion', 'STRUCT.KIND must be ''struct'' or ''union''.');
    end
    S.KIND = raw.KIND;
  end
  S.PASS = 'pointer';
  if isfield(raw, 'PASS') && ~isempty(raw.PASS)
    if ~ischar(raw.PASS) || ~any(strcmp(raw.PASS, {'pointer', 'value'}))
      error('ngen:invalidStructStructPassPointerValue', 'STRUCT.PASS must be ''pointer'' or ''value''.');
    end
    S.PASS = raw.PASS;
  end
  nextPath = [seenPath, {raw.NAME}];
  fields = ngen_empty_field_array();
  seen = {};
  for k = 1:numel(raw.FIELDS)
    f = raw.FIELDS(k);
    if ~isfield(f, 'NAME') || ~ischar(f.NAME) || isempty(regexp(f.NAME, '^[A-Za-z_][A-Za-z0-9_]*$', 'once'))
      error('ngen:invalidStructEachStructFieldNeeds3', 'Each struct field needs a valid C identifier NAME.');
    end
    if any(strcmp(seen, f.NAME))
      error('ngen:invalidStructDuplicateStructFieldName', 'Duplicate struct field name.');
    end
    seen{end + 1} = f.NAME; %#ok<AGROW>
    hasRecord = isfield(f, 'STRUCT') && ~isempty(f.STRUCT) && isstruct(f.STRUCT);
    hasLength = isfield(f, 'LENGTH') && ~isempty(f.LENGTH);
    if hasRecord && hasLength
      error('ngen:invalidStructArrayOfRecords', 'Unsupported struct field (array of records is out of scope): %s', f.NAME);
    end
    if hasRecord
      fields(end + 1) = ngen_record_field(f, nextPath); %#ok<AGROW>
    elseif hasLength
      fields(end + 1) = ngen_array_field(f); %#ok<AGROW>
    else
      fields(end + 1) = ngen_scalar_field(f); %#ok<AGROW>
    end
  end
  S.FIELDS = fields;
end
%=============================================================================
% A flat scalar field: exactly the historical {NAME, TYPE} record, kept
% byte-identical so pre-existing flat structs generate unchanged code.
function e = ngen_scalar_field(f)
  if ~isfield(f, 'TYPE') || ~ischar(f.TYPE)
    error('ngen:invalidStructEachStructFieldNeeds', 'Each struct field needs a scalar TYPE.');
  end
  info = ngen_scalar_field_info(f.TYPE);
  e = ngen_make_field(f.NAME, 'scalar', f.TYPE, info.c_type, info.scalar_getter, ...
    info.scalar_ctor, info.nelson_type, [], []);
end
%=============================================================================
% A fixed-size scalar array field 'T v[N]': a scalar element TYPE plus a
% compile-time positive-integer LENGTH. Bound to an N-element Nelson row vector.
function e = ngen_array_field(f)
  if ~isfield(f, 'TYPE') || ~ischar(f.TYPE)
    error('ngen:invalidStructEachStructFieldNeeds2', 'Each struct field needs a scalar element TYPE.');
  end
  N = f.LENGTH;
  if ~isnumeric(N) || ~isscalar(N) || ~isfinite(N) || N < 1 || N ~= floor(N)
    error('ngen:invalidStructArrayLength', 'Struct array field LENGTH must be a positive integer: %s', f.NAME);
  end
  info = ngen_scalar_field_info(f.TYPE);
  e = ngen_make_field(f.NAME, 'array', f.TYPE, info.c_type, info.scalar_getter, ...
    info.scalar_ctor, info.nelson_type, double(N), []);
end
%=============================================================================
% A nested struct/union field: the field TYPE is another defined record. RECORD
% holds the normalized nested descriptor; the nested record is never passed on
% its own, so PASS is irrelevant and defaulted.
function e = ngen_record_field(f, seenPath)
  sub = ngen_normalize_record(f.STRUCT, seenPath);
  e = ngen_make_field(f.NAME, 'record', '', sub.NAME, '', '', '', [], sub);
end
%=============================================================================
% Resolve and validate a scalar field TYPE (shared by scalar and array fields).
function info = ngen_scalar_field_info(TYPE)
  info = ngen_type_info(TYPE);
  if info.is_array || info.is_char || info.is_complex || info.is_opaque || info.is_struct || isempty(info.scalar_ctor)
    error('ngen:invalidStructFieldType', 'Unsupported transparent struct field type: %s. Only flat scalar fields (double, single, logical, int8..int64, uint8..uint64) are supported.', TYPE);
  end
end
%=============================================================================
function e = ngen_make_field(NAME, FKIND, TYPE, CTYPE, GETTER, CTOR, NELSON_TYPE, LENGTH, RECORD)
  e = struct('NAME', NAME, 'FKIND', FKIND, 'TYPE', TYPE, 'CTYPE', CTYPE, ...
    'GETTER', GETTER, 'CTOR', CTOR, 'NELSON_TYPE', NELSON_TYPE, ...
    'LENGTH', LENGTH, 'RECORD', RECORD);
end
%=============================================================================
function fields = ngen_empty_field_array()
  fields = struct('NAME', {}, 'FKIND', {}, 'TYPE', {}, 'CTYPE', {}, 'GETTER', {}, ...
    'CTOR', {}, 'NELSON_TYPE', {}, 'LENGTH', {}, 'RECORD', {});
end
%=============================================================================
