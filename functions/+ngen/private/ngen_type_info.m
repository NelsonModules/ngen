%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% info = ngen_type_info(TYPE)
%   Single source of truth for the code generator. Maps an ngen variable TYPE
%   token onto the Nelson ArrayOf marshalling facts every emitter needs, so the
%   emitters stay type-agnostic and new types are added here only.
%
%   Fields:
%     nelson_type      NelsonType enum spelling (e.g. 'NLS_INT32') used by
%                      promoteType(...) and allocateArrayOf(...).
%     c_type           native C scalar spelling used in the extern signature and
%                      the (c_type*) casts (e.g. 'int32', 'double',
%                      'std::complex<double>'). Legacy 'integer' keeps 'int'.
%     scalar_getter    ArrayOf scalar accessor name (metadata / documentation).
%     row_factory      ArrayOf::<name>(len) factory for a 1-by-len result, or ''
%                      when the class has no count-based row factory.
%     matrix_factory   ArrayOf::<name>(m,n) factory for an m-by-n result, or ''
%                      when the class has no count-based 2-D factory.
%     is_flat          true when the payload is a contiguous native buffer that
%                      a (c_type*, rows, cols) symbol can consume directly.
%     is_array         true for the '_array' variant (m-by-n), false for scalar.
%     is_char          true only for 'character' (row-string, bespoke path).
%     is_complex       true for 'dcomplex' / 'scomplex' (interleaved [re,im]).
%     needs_complex_header  true when the generated .cpp must #include <complex>.
%     local_ptr_glue   exact spelling inserted between c_type and NAME in the
%                      LOCAL-variable pointer declaration; kept per-type to
%                      reproduce the historical output byte-for-byte.
%     is_opaque        true only for the 'opaque' handle type: an opaque C
%                      pointer (Foo* / void*) carried across the ABI as the raw
%                      pointer and represented on the Nelson side as a uint64
%                      scalar holding the pointer value. It is NOT a flat buffer
%                      (is_flat is false); every emitter takes a dedicated
%                      handle branch for it (read a uint64 scalar and cast to the
%                      pointer on input, cast the pointer back to a uint64 scalar
%                      on output/return). It has no '_array' variant.
%     is_struct        true only for the 'struct' type: a transparent C struct of
%                      flat scalar fields mapped to a Nelson struct, marshalled
%                      field-by-field. It is NOT a flat buffer (is_flat is false);
%                      its c_type / nelson_type are empty because the concrete C
%                      struct name and field list live on the VARIABLE's STRUCT
%                      descriptor, not in the type token. It has no '_array'
%                      variant. Every emitter takes a dedicated struct branch.
%     scalar_ctor      ArrayOf static scalar-constructor name for a numeric class
%                      (e.g. 'doubleScalar', 'int32Scalar', 'logicalScalar'),
%                      used to write a C struct field back into a Nelson struct.
%                      Empty for classes without a plain (value) scalar ctor.
%
%   A '_array' suffix selects the m-by-n variant of the same class; everything
%   else is a scalar. Unknown tokens raise ngen:unsupportedType.
function info = ngen_type_info(TYPE)
  if ~ischar(TYPE)
    error('ngen:unsupportedType', 'Unsupported ngen variable type.');
  end
  is_array = false;
  base = TYPE;
  if length(TYPE) > 6 && strcmp(TYPE(end - 5:end), '_array')
    is_array = true;
    base = TYPE(1:end - 6);
  end
  info = ngen_base_type_info(base);
  if isempty(info)
    error('ngen:unsupportedType', 'Unsupported ngen variable type.');
  end
  if info.is_opaque && is_array
    % An opaque handle is a single pointer value; there is no array-of-handles
    % marshalling in this phase.
    error('ngen:unsupportedType', 'Unsupported ngen variable type.');
  end
  if info.is_struct && is_array
    % A transparent struct is a single scalar record; there is no
    % array-of-structs marshalling in this phase.
    error('ngen:unsupportedType', 'Unsupported ngen variable type.');
  end
  info.is_array = is_array;

  % Historical LOCAL pointer-declaration spacing (accidental but locked to keep
  % pre-existing generated sources byte-identical). New types use ' *'.
  info.local_ptr_glue = ' *';
  if strcmp(TYPE, 'double')
    info.local_ptr_glue = '*';
  elseif strcmp(TYPE, 'integer')
    info.local_ptr_glue = '* ';
  elseif strcmp(TYPE, 'integer_array')
    info.local_ptr_glue = '* ';
  elseif strcmp(TYPE, 'double_array')
    info.local_ptr_glue = ' * ';
  end
end
%=============================================================================
function info = ngen_base_type_info(base)
  info = [];
  switch base
    case 'character'
      info = ngen_make_type_info('NLS_CHAR', 'char', 'asWideString', '', '', true, true, false, false);
    case 'double'
      info = ngen_make_type_info('NLS_DOUBLE', 'double', 'asDoubleScalar', 'doubleRowVector', 'doubleMatrix2d', true, false, false, false);
    case 'single'
      info = ngen_make_type_info('NLS_SINGLE', 'single', 'asSingleScalar', 'singleRowVector', 'singleMatrix2d', true, false, false, false);
    case 'logical'
      info = ngen_make_type_info('NLS_LOGICAL', 'logical', 'asLogicalScalar', '', '', true, false, false, false);
    case 'int8'
      info = ngen_make_type_info('NLS_INT8', 'int8', 'asInt8Scalar', 'int8RowVector', 'int8Matrix2d', true, false, false, false);
    case 'int16'
      info = ngen_make_type_info('NLS_INT16', 'int16', 'asInt16Scalar', 'int16RowVector', 'int16Matrix2d', true, false, false, false);
    case 'int32'
      info = ngen_make_type_info('NLS_INT32', 'int32', 'asInt32Scalar', 'int32RowVector', 'int32Matrix2d', true, false, false, false);
    case 'int64'
      info = ngen_make_type_info('NLS_INT64', 'int64', 'asInt64Scalar', 'int64RowVector', 'int64Matrix2d', true, false, false, false);
    case 'uint8'
      info = ngen_make_type_info('NLS_UINT8', 'uint8', 'asUint8Scalar', 'uint8RowVector', 'uint8Matrix2d', true, false, false, false);
    case 'uint16'
      info = ngen_make_type_info('NLS_UINT16', 'uint16', 'asUint16Scalar', 'uint16RowVector', 'uint16Matrix2d', true, false, false, false);
    case 'uint32'
      info = ngen_make_type_info('NLS_UINT32', 'uint32', 'asUint32Scalar', 'uint32RowVector', 'uint32Matrix2d', true, false, false, false);
    case 'uint64'
      info = ngen_make_type_info('NLS_UINT64', 'uint64', 'asUint64Scalar', 'uint64RowVector', 'uint64Matrix2d', true, false, false, false);
    case 'integer'
      % Legacy alias of int32 that keeps the historical 'int' C spelling.
      info = ngen_make_type_info('NLS_INT32', 'int', 'asInt32Scalar', 'int32RowVector', 'int32Matrix2d', true, false, false, false);
    case 'dcomplex'
      info = ngen_make_type_info('NLS_DCOMPLEX', 'std::complex<double>', 'asDoubleComplexScalar', '', '', true, false, true, true);
    case 'scomplex'
      info = ngen_make_type_info('NLS_SCOMPLEX', 'std::complex<float>', 'asSingleComplexScalar', '', '', true, false, true, true);
    case 'opaque'
      % Opaque handle: a raw C pointer (Foo* / void*) carried across the ABI as
      % the pointer and represented on the Nelson side as a uint64 scalar. The
      % ABI type is 'void*' (all object pointers are ABI-compatible under C
      % linkage, so no header / forward declaration is needed); is_flat is false
      % because it is not a contiguous buffer but a single handle value.
      info = ngen_make_type_info('NLS_UINT64', 'void*', 'asUint64Scalar', '', '', false, false, false, false);
      info.is_opaque = true;
    case 'struct'
      % Transparent struct: a C struct of flat scalar fields mapped to a Nelson
      % struct. The concrete C struct name / field list live on the VARIABLE's
      % STRUCT descriptor, so c_type and nelson_type stay empty here; is_flat is
      % false (it is a record, not a contiguous buffer).
      info = ngen_make_type_info('', '', '', '', '', false, false, false, false);
      info.is_struct = true;
    otherwise
      info = [];
  end
  if ~isempty(info)
    info.scalar_ctor = ngen_scalar_ctor_for(base);
  end
end
%=============================================================================
% ArrayOf static scalar-constructor name for a numeric base class, used to write
% a C struct field value back into a Nelson struct. Empty for classes with no
% plain (single-value) scalar constructor (character / complex / opaque /
% struct), which are out of scope as transparent struct fields this phase.
function ctor = ngen_scalar_ctor_for(base)
  switch base
    case 'double'
      ctor = 'doubleScalar';
    case 'single'
      ctor = 'singleScalar';
    case 'logical'
      ctor = 'logicalScalar';
    case 'int8'
      ctor = 'int8Scalar';
    case 'int16'
      ctor = 'int16Scalar';
    case 'int32'
      ctor = 'int32Scalar';
    case 'int64'
      ctor = 'int64Scalar';
    case 'uint8'
      ctor = 'uint8Scalar';
    case 'uint16'
      ctor = 'uint16Scalar';
    case 'uint32'
      ctor = 'uint32Scalar';
    case 'uint64'
      ctor = 'uint64Scalar';
    case 'integer'
      ctor = 'int32Scalar';
    otherwise
      ctor = '';
  end
end
%=============================================================================
function info = ngen_make_type_info(nelson_type, c_type, scalar_getter, row_factory, matrix_factory, is_flat, is_char, is_complex, needs_complex_header)
  info = struct();
  info.nelson_type = nelson_type;
  info.c_type = c_type;
  info.scalar_getter = scalar_getter;
  info.row_factory = row_factory;
  info.matrix_factory = matrix_factory;
  info.is_flat = is_flat;
  info.is_char = is_char;
  info.is_complex = is_complex;
  info.needs_complex_header = needs_complex_header;
  info.is_array = false;
  info.is_opaque = false;
  info.is_struct = false;
  info.scalar_ctor = '';
  info.local_ptr_glue = ' *';
end
%=============================================================================
