%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% m = ngen_struct_registry_lookup(TYPETOKENS, STRUCTS)
%   Recognize a C type-specifier token sequence TYPETOKENS (as produced by
%   ngen_c_tokenize / ngen_split_param, including '*' declarator punctuation) as
%   a reference to a DEFINED, TRANSPARENT struct/union captured in the STRUCTS
%   registry (report.structs from ngen.fromheader's python backend: a struct
%   array {kind, name, fields}). Used to bind a 'const Config*' / 'Config*' /
%   by-value 'Config' / 'struct Point' parameter or return to a Nelson struct.
%
%   Returns a struct m with fields:
%     matched    true when TYPETOKENS names a struct/union in the registry
%     ok         true when it is BINDABLE
%     reason     when matched but not ok, why it cannot be bound
%     name       the C record spelling to emit / bind (the registry record name)
%     kind       'struct' or 'union' (the registry record kind)
%     fields     a raw field descriptor array {NAME, TYPE, LENGTH, STRUCT} in
%                declaration order, ready to feed ngen_struct_desc (a nested
%                record field carries TYPE 'struct' + a nested STRUCT descriptor;
%                a fixed-size scalar array field carries a scalar TYPE + LENGTH)
%     pointer    indirection level (0 = by value, 1 = by pointer)
%     is_const   true when the (pointee) type is const-qualified
%
%   When TYPETOKENS does not name a registry struct, m.matched is false and the
%   caller falls through to ngen_map_c_type (so non-struct types are unchanged).
%   Scalar, fixed-size scalar-array and nested-record fields are in scope; a
%   struct with a pointer, a bitfield, a flexible array or a multi-dimensional
%   array field is matched but not ok (a precise stub).
function m = ngen_struct_registry_lookup(TYPETOKENS, STRUCTS)
  m = struct('matched', false, 'ok', false, 'reason', '', 'name', '', 'kind', 'struct', ...
    'fields', ngen_empty_raw_fields(), 'pointer', 0, 'is_const', false);
  if ~iscell(TYPETOKENS) || isempty(TYPETOKENS) || isempty(STRUCTS)
    return
  end
  is_const = false;
  pointer = 0;
  hasStructKw = false;
  specIds = {};
  for k = 1:numel(TYPETOKENS)
    tok = TYPETOKENS{k};
    switch tok
      case 'const'
        is_const = true;
      case {'volatile', 'restrict', '__restrict', 'register'}
        % qualifier noise.
      case '*'
        pointer = pointer + 1;
      case '['
        pointer = pointer + 1;
      case ']'
        % closing bracket, no extra level.
      case {'struct', 'union'}
        hasStructKw = true;
      otherwise
        if ~isempty(regexp(tok, '^[A-Za-z_]\w*$', 'once')) && isempty(regexp(tok, '^\d+$', 'once'))
          specIds{end + 1} = tok; %#ok<AGROW>
        end
    end
  end
  % The struct reference name: the tag after struct/union, else a lone typedef id.
  refName = '';
  if hasStructKw && ~isempty(specIds)
    refName = specIds{1};
  elseif ~hasStructKw && numel(specIds) == 1
    refName = specIds{1};
  end
  if isempty(refName)
    return
  end
  rec = ngen_find_record(STRUCTS, refName);
  if isempty(rec)
    return
  end
  m.matched = true;
  m.name = refName;
  m.kind = ngen_record_kind(rec);
  m.pointer = pointer;
  m.is_const = is_const;
  if pointer >= 2
    m.reason = ['struct ''', refName, ''' used through a double pointer (or higher) is not supported'];
    return
  end
  [fields, fieldOk, fieldReason] = ngen_struct_fields_to_ngen(rec, STRUCTS, {refName});
  if ~fieldOk
    m.reason = ['struct ''', refName, ''' has a non-bindable field: ', fieldReason];
    return
  end
  m.fields = fields;
  m.ok = true;
end
%=============================================================================
% Find a registry record by name (tag or typedef name), or [] when absent.
function rec = ngen_find_record(STRUCTS, name)
  rec = [];
  for k = 1:numel(STRUCTS)
    if strcmp(char(STRUCTS(k).name), name)
      rec = STRUCTS(k);
      return
    end
  end
end
%=============================================================================
% The record kind ('struct' or 'union'), defaulting to 'struct'.
function kind = ngen_record_kind(rec)
  kind = 'struct';
  if isfield(rec, 'kind') && ~isempty(rec.kind) && strcmp(char(rec.kind), 'union')
    kind = 'union';
  end
end
%=============================================================================
% Map each registry field of REC to a raw ngen field descriptor, threading the
% STRUCTS registry so a nested-record field is bound recursively. SEEN is the
% stack of record names on the current nesting path (cycle guard). Returns ok =
% false and a reason (naming the offending field) on the first out-of-scope one.
function [fields, ok, reason] = ngen_struct_fields_to_ngen(rec, STRUCTS, seen)
  fields = ngen_empty_raw_fields();
  ok = false;
  reason = '';
  fs = rec.fields;
  if ~isstruct(fs) || isempty(fs)
    reason = 'no fields captured';
    return
  end
  for j = 1:numel(fs)
    f = fs(j);
    fname = char(f.name);
    if isempty(fname)
      reason = 'an unnamed field (bitfield / anonymous member)';
      return
    end
    ftype = f.type;
    ptr = 0;
    if isfield(ftype, 'ptr')
      ptr = double(ftype.ptr);
    end
    dims = ngen_field_dims(ftype);
    baseName = ngen_record_ref_name(char(ftype.base));

    % A nested struct/union field: the base names another defined record and the
    % field is a plain value (no pointer, no array).
    if ptr == 0 && isempty(dims) && ~isempty(baseName)
      sub = ngen_find_record(STRUCTS, baseName);
      if ~isempty(sub)
        if any(strcmp(seen, baseName))
          reason = [fname, ' (recursive record ', baseName, ')'];
          return
        end
        [subFields, subOk, subReason] = ngen_struct_fields_to_ngen(sub, STRUCTS, [seen, {baseName}]);
        if ~subOk
          reason = [fname, ' -> ', subReason];
          return
        end
        subDesc = struct('NAME', baseName, 'KIND', ngen_record_kind(sub), ...
          'FIELDS', subFields, 'PASS', 'value');
        fields(end + 1) = ngen_raw_field(fname, 'struct', [], subDesc); %#ok<AGROW>
        continue
      end
    end

    % A fixed-size scalar array field 'T v[N]': the indirection is exactly one
    % array dimension of a compile-time positive size, over a scalar element.
    if ptr == 1 && numel(dims) == 1 && ~isempty(dims{1})
      N = dims{1};
      if ~(isnumeric(N) && isscalar(N) && isfinite(N) && N >= 1 && N == floor(N))
        reason = [fname, ' has a non-constant array size'];
        return
      end
      [etype, escalar] = ngen_scalar_ngen_type(char(ftype.base));
      if ~escalar
        reason = [fname, ' (', char(ftype.base), '[])'];
        return
      end
      fields(end + 1) = ngen_raw_field(fname, etype, double(N), []); %#ok<AGROW>
      continue
    end

    % A multi-dimensional array field is out of scope.
    if numel(dims) > 1
      reason = [fname, ' is a multi-dimensional array (out of scope)'];
      return
    end

    % A pointer field is out of scope.
    if ptr > 0
      reason = [fname, ' is a pointer'];
      return
    end

    % A flat scalar field.
    [stype, sscalar] = ngen_scalar_ngen_type(char(ftype.base));
    if ~sscalar
      reason = [fname, ' (', char(ftype.base), ')'];
      return
    end
    fields(end + 1) = ngen_raw_field(fname, stype, [], []); %#ok<AGROW>
  end
  ok = true;
end
%=============================================================================
% Resolve a captured field base spelling to a scalar ngen TYPE. Returns
% (type, true) for a plain scalar with a value constructor, ('', false) else.
function [ngenType, isScalar] = ngen_scalar_ngen_type(base)
  ngenType = '';
  isScalar = false;
  tokens = ngen_c_tokenize(base);
  pm = ngen_map_c_type(tokens);
  if ~strcmp(pm.category, 'scalar')
    return
  end
  info = ngen_type_info(pm.ngen_type);
  if isempty(info.scalar_ctor)
    return
  end
  ngenType = pm.ngen_type;
  isScalar = true;
end
%=============================================================================
% The captured array dimensions of a field type as a cell array (one entry per
% dimension: a positive integer for a compile-time size, or [] for an unspecified
% or non-constant one). Empty when the field is not an array. The python backend
% records these in ftype.dims; older payloads without the field yield {}.
function dims = ngen_field_dims(ftype)
  dims = {};
  if ~isfield(ftype, 'dims') || isempty(ftype.dims)
    return
  end
  raw = ftype.dims;
  if ~iscell(raw)
    if isnumeric(raw)
      raw = num2cell(raw);
    else
      raw = {raw};
    end
  end
  dims = cell(1, numel(raw));
  for k = 1:numel(raw)
    d = raw{k};
    if isnumeric(d) && isscalar(d) && isfinite(d) && d >= 1 && d == floor(d)
      dims{k} = double(d);
    elseif ischar(d) && ~isempty(regexp(d, '^\d+$', 'once'))
      dims{k} = str2double(d);
    else
      dims{k} = [];
    end
  end
end
%=============================================================================
% Extract the record reference identifier from a captured base spelling: the tag
% after a 'struct '/'union ' keyword, or a lone typedef identifier. Empty when
% the base is a built-in / multi-word scalar spelling ('unsigned int', 'double').
function name = ngen_record_ref_name(base)
  name = '';
  base = strtrim(base);
  m = regexp(base, '^(struct|union)\s+([A-Za-z_]\w*)$', 'tokens', 'once');
  if ~isempty(m)
    name = m{2};
    return
  end
  if ~isempty(regexp(base, '^[A-Za-z_]\w*$', 'once'))
    name = base;
  end
end
%=============================================================================
function e = ngen_raw_field(NAME, TYPE, LENGTH, STRUCT)
  e = struct('NAME', NAME, 'TYPE', TYPE, 'LENGTH', LENGTH, 'STRUCT', STRUCT);
end
%=============================================================================
function fields = ngen_empty_raw_fields()
  fields = struct('NAME', {}, 'TYPE', {}, 'LENGTH', {}, 'STRUCT', {});
end
%=============================================================================
