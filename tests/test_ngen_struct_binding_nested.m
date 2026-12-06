%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Extended transparent record binding: on top of the flat-scalar struct
% (test_ngen_struct_binding.m), ngen also marshals three richer field shapes to
% and from a Nelson scalar struct, field by field:
%   (1) NESTED structs   - a field whose type is another defined record. The C
%       record definitions are emitted in dependency order (nested first) and the
%       Nelson nested struct is marshalled recursively.
%   (2) ARRAY fields     - a fixed-size scalar array 'T v[N]' bound to a Nelson
%       field holding an N-element row vector (length-validated on read).
%   (3) UNIONS           - a C union bound to a Nelson struct exposing ALL its
%       members (overlapping storage: only one member is meaningful at a time).
%
% (A) Gateway generation asserts the generated builtin source for each shape.
% (B) A GATED BUILD scaffolds a builtin module, authors a real C source with a
%     nested struct, an array field and a union, builds it, loads it and drives
%     it from Nelson end to end. Skips cleanly when the toolchain is absent.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
% (A) Gateway generation for the three extended shapes.
%=============================================================================
dest = strrep([tempdir(), 'ngen_structext_', createGUID()], '\', '/');
try
  mkdir(dest);

  % (1) NESTED: Rect { Point origin; double w; double h }, Point { double x, y }.
  ptField = struct('NAME', 'Point', 'FIELDS', ...
    struct('NAME', {'x', 'y'}, 'TYPE', {'double', 'double'}), 'PASS', 'value');
  rectFields = struct('NAME', {'origin', 'w', 'h'}, 'TYPE', {'struct', 'double', 'double'}, ...
    'LENGTH', {[], [], []}, 'STRUCT', {ptField, [], []});
  Fn = struct();
  Fn.NELSON_NAME = 'grow_rect'; Fn.NELSON_NAMESPACE = ''; Fn.MODULE_NAME = 'geo';
  Fn.SYMBOL = 'grow_rect'; Fn.LANGUAGE = 'c'; Fn.CALLING = 'byval';
  Fn.VARIABLES = struct([]);
  Fn.VARIABLES(1).NAME = 'in'; Fn.VARIABLES(1).TYPE = 'struct'; Fn.VARIABLES(1).MODE = 'input';
  Fn.VARIABLES(1).STRUCT = struct('NAME', 'Rect', 'FIELDS', rectFields, 'PASS', 'pointer');
  Fn.VARIABLES(2).NAME = 'out'; Fn.VARIABLES(2).TYPE = 'struct'; Fn.VARIABLES(2).MODE = 'output';
  Fn.VARIABLES(2).STRUCT = struct('NAME', 'Rect', 'FIELDS', rectFields, 'PASS', 'pointer');
  ngen.gateway(Fn, dest);
  cppN = fileread([dest, '/grow_rectBuiltin.cpp']);
  % Nested record C definitions: Point emitted BEFORE Rect (dependency order).
  assert_istrue(contains(cppN, 'typedef struct Point'));
  assert_istrue(contains(cppN, 'typedef struct Rect'));
  assert_istrue(strfind(cppN, 'typedef struct Point') < strfind(cppN, 'typedef struct Rect'));
  assert_istrue(contains(cppN, '    Point origin;'));
  % Nested read: the nested field is validated as a scalar struct and read
  % recursively into the C sub-struct.
  assert_istrue(contains(cppN, 'ArrayOf in_field_origin = in.field("origin");'));
  assert_istrue(contains(cppN, 'if (!in_field_origin.isStruct() || !in_field_origin.isScalar())'));
  assert_istrue(contains(cppN, 'in_cstruct.origin.x = (double)in_field_origin_field_x.asDoubleScalar();'));
  % Nested write-back: a nested Nelson scalar struct is built and pushed.
  assert_istrue(contains(cppN, 'ArrayOf out_origin_output = ArrayOf::structScalar(out_origin_fieldnames, out_origin_fieldvalues);'));
  assert_istrue(contains(cppN, 'out_fieldvalues.push_back(out_origin_output);'));

  % (2) ARRAY FIELD: Vec3 { double v[3]; int32 tag }.
  vecFields = struct('NAME', {'v', 'tag'}, 'TYPE', {'double', 'int32'}, 'LENGTH', {3, []});
  Fa = struct();
  Fa.NELSON_NAME = 'scale_vec'; Fa.NELSON_NAMESPACE = ''; Fa.MODULE_NAME = 'geo';
  Fa.SYMBOL = 'scale_vec'; Fa.LANGUAGE = 'c'; Fa.CALLING = 'byval';
  Fa.VARIABLES = struct([]);
  Fa.VARIABLES(1).NAME = 'in'; Fa.VARIABLES(1).TYPE = 'struct'; Fa.VARIABLES(1).MODE = 'input';
  Fa.VARIABLES(1).STRUCT = struct('NAME', 'Vec3', 'FIELDS', vecFields, 'PASS', 'pointer');
  Fa.VARIABLES(2).NAME = 'out'; Fa.VARIABLES(2).TYPE = 'struct'; Fa.VARIABLES(2).MODE = 'output';
  Fa.VARIABLES(2).STRUCT = struct('NAME', 'Vec3', 'FIELDS', vecFields, 'PASS', 'pointer');
  ngen.gateway(Fa, dest);
  cppA = fileread([dest, '/scale_vecBuiltin.cpp']);
  % Fixed-size array field in the C record and length-validated element copy.
  assert_istrue(contains(cppA, '    double v[3];'));
  assert_istrue(contains(cppA, 'if ((int)in_field_v.elementCount() != 3)'));
  assert_istrue(contains(cppA, 'in_field_v.promoteType(NLS_DOUBLE);'));
  assert_istrue(contains(cppA, 'std::copy(in_field_v_ptr, in_field_v_ptr + 3, in_cstruct.v);'));
  % Array write-back: an owning 1-by-3 row vector filled from the C array.
  assert_istrue(contains(cppA, 'double *out_v_ptr = (double*)ArrayOf::allocateArrayOf(NLS_DOUBLE, (indexType)3, stringVector(), false);'));
  assert_istrue(contains(cppA, 'std::copy(out_cstruct.v, out_cstruct.v + 3, out_v_ptr);'));
  assert_istrue(contains(cppA, 'ArrayOf out_v_value(NLS_DOUBLE, Dimensions((indexType)1, (indexType)3), (void*)out_v_ptr);'));

  % (3) UNION: Value { double d; int32 i } returned by value.
  valFields = struct('NAME', {'d', 'i'}, 'TYPE', {'double', 'int32'});
  Fu = struct();
  Fu.NELSON_NAME = 'make_val'; Fu.NELSON_NAMESPACE = ''; Fu.MODULE_NAME = 'geo';
  Fu.SYMBOL = 'make_val'; Fu.LANGUAGE = 'c'; Fu.CALLING = 'byval';
  Fu.VARIABLES = struct([]);
  Fu.VARIABLES(1).NAME = 'x'; Fu.VARIABLES(1).TYPE = 'double'; Fu.VARIABLES(1).MODE = 'input'; Fu.VARIABLES(1).STRUCT = [];
  Fu.VARIABLES(2).NAME = 'u'; Fu.VARIABLES(2).TYPE = 'struct'; Fu.VARIABLES(2).MODE = 'output';
  Fu.VARIABLES(2).STRUCT = struct('NAME', 'Value', 'KIND', 'union', 'FIELDS', valFields, 'PASS', 'value');
  ngen.gateway(Fu, dest);
  cppU = fileread([dest, '/make_valBuiltin.cpp']);
  % The record is emitted as a union and returned by value into the C union.
  assert_istrue(contains(cppU, 'typedef union Value'));
  assert_istrue(contains(cppU, 'extern Value make_val ( double X);'));
  assert_istrue(contains(cppU, 'u_cstruct = make_val ( *x_ptr);'));
  % All union members are exposed as Nelson fields.
  assert_istrue(contains(cppU, 'u_fieldnames.push_back("d");'));
  assert_istrue(contains(cppU, 'u_fieldnames.push_back("i");'));

  rmdir(dest, 's');
catch ex
  if isdir(dest)
    try
      rmdir(dest, 's');
    catch
    end
  end
  rethrow(ex);
end
%=============================================================================
% (A2) Descriptor validation rejects the documented out-of-scope shapes: gateway
%      generation raises rather than emit unsound code.
%=============================================================================
destBad = strrep([tempdir(), 'ngen_structext_bad_', createGUID()], '\', '/');
mkdir(destBad);
try
  % An array-of-records field (LENGTH + a nested record) is out of scope.
  badArr = struct('NAME', 'B', 'FIELDS', ...
    struct('NAME', {'p'}, 'TYPE', {'struct'}, 'LENGTH', {2}, ...
    'STRUCT', {struct('NAME', 'Point', 'FIELDS', struct('NAME', {'x'}, 'TYPE', {'double'}))}), 'PASS', 'pointer');
  Fbad = struct();
  Fbad.NELSON_NAME = 'f_bad'; Fbad.NELSON_NAMESPACE = ''; Fbad.MODULE_NAME = 'm';
  Fbad.SYMBOL = 'f_bad'; Fbad.LANGUAGE = 'c'; Fbad.CALLING = 'byval';
  Fbad.VARIABLES = struct([]);
  Fbad.VARIABLES(1).NAME = 'b'; Fbad.VARIABLES(1).TYPE = 'struct'; Fbad.VARIABLES(1).MODE = 'input';
  Fbad.VARIABLES(1).STRUCT = badArr;
  Fbad.VARIABLES(2).NAME = 'r'; Fbad.VARIABLES(2).TYPE = 'double'; Fbad.VARIABLES(2).MODE = 'output'; Fbad.VARIABLES(2).STRUCT = [];
  raised = false;
  try
    ngen.gateway(Fbad, destBad);
  catch
    raised = true;
  end
  assert_istrue(raised);

  % A non-integer LENGTH is rejected.
  badLen = struct('NAME', 'C', 'FIELDS', ...
    struct('NAME', {'v'}, 'TYPE', {'double'}, 'LENGTH', {2.5}), 'PASS', 'pointer');
  Flen = Fbad;
  Flen.NELSON_NAME = 'f_len'; Flen.SYMBOL = 'f_len';
  Flen.VARIABLES(1).STRUCT = badLen;
  raised = false;
  try
    ngen.gateway(Flen, destBad);
  catch
    raised = true;
  end
  assert_istrue(raised);
  rmdir(destBad, 's');
catch ex
  if isdir(destBad)
    try
      rmdir(destBad, 's');
    catch
    end
  end
  rethrow(ex);
end
%=============================================================================
% (A3) ngen.fromheader recognizes the three extended shapes from a DEFINED
%      record captured in report.structs (python backend). Skips cleanly when the
%      python/pycparser backend is unavailable (the .m parser captures no bodies).
%=============================================================================
hdr = [tempdir(), 'ngen_structext_hdr_', createGUID(), '.h'];
try
  filewrite(hdr, { ...
    'typedef struct Point { double x; double y; } Point;', ...
    'typedef struct Rect { Point origin; double w; double h; } Rect;', ...
    'void grow_rect(const Rect* in, Rect* out);', ...
    'typedef struct Vec3 { double v[3]; int tag; } Vec3;', ...
    'void scale_vec(const Vec3* in, Vec3* out);', ...
    'typedef union Value { double d; int i; } Value;', ...
    'Value make_val(double x);' });
  [Dh, reph] = ngen.fromheader(hdr, 'Module', 'geo', 'Namespace', 'Geo', 'Backend', 'auto');
  if strcmp(reph.backend, 'python')
    % All three functions bind; nothing stubs.
    assert_isequal(reph.descriptorCount, 3);
    assert_isequal(reph.stubCount, 0);

    % NESTED: Rect binds recursively (origin is a nested Point record).
    fr = ngen_se_fun(Dh, 'grow_rect');
    vin = ngen_se_var(fr, 'in');
    assert_isequal(vin.TYPE, 'struct');
    assert_isequal(vin.STRUCT.NAME, 'Rect');
    assert_isequal(vin.STRUCT.FIELDS(1).NAME, 'origin');
    assert_isequal(vin.STRUCT.FIELDS(1).TYPE, 'struct');
    assert_isequal(vin.STRUCT.FIELDS(1).STRUCT.NAME, 'Point');
    assert_isequal(numel(vin.STRUCT.FIELDS(1).STRUCT.FIELDS), 2);

    % ARRAY FIELD: Vec3.v is a fixed-size scalar array of length 3.
    fv = ngen_se_fun(Dh, 'scale_vec');
    vv = ngen_se_var(fv, 'in');
    assert_isequal(vv.STRUCT.FIELDS(1).NAME, 'v');
    assert_isequal(vv.STRUCT.FIELDS(1).TYPE, 'double');
    assert_isequal(vv.STRUCT.FIELDS(1).LENGTH, 3);

    % UNION: make_val returns a Value union by value; KIND is preserved so the
    % generated typedef is a union (matching the native layout).
    fm = ngen_se_fun(Dh, 'make_val');
    vr = ngen_se_var(fm, 'make_val_result');
    assert_isequal(vr.STRUCT.NAME, 'Value');
    assert_isequal(vr.STRUCT.KIND, 'union');
    assert_isequal(vr.STRUCT.PASS, 'value');

    % The bound descriptors generate a real gateway with the union kind and the
    % nested record definitions in dependency order.
    gdest = strrep([tempdir(), 'ngen_structext_fh_', createGUID()], '\', '/');
    mkdir(gdest);
    ngen.gateway(Dh, gdest);
    cppRect = fileread([gdest, '/grow_rectBuiltin.cpp']);
    assert_istrue(contains(cppRect, 'typedef struct Point'));
    assert_istrue(strfind(cppRect, 'typedef struct Point') < strfind(cppRect, 'typedef struct Rect'));
    cppVal = fileread([gdest, '/make_valBuiltin.cpp']);
    assert_istrue(contains(cppVal, 'typedef union Value'));
    rmdir(gdest, 's');
  end
  delete(hdr);
catch ex
  if isfile(hdr)
    delete(hdr);
  end
  rethrow(ex);
end
%=============================================================================
% (B) GATED BUILD: a real C library exercising a nested struct, an array field
%     and a union, built into a builtin module, loaded and driven end to end.
%=============================================================================
NAME = 'nstmod';
parent = ngen_se_fwd([tempdir(), 'ngen_nstb_', createGUID()]);
loaded = false;
try
  mkdir(parent);
  created = ngen_se_fwd(ngen.module(NAME, parent, 'Kind', 'builtin'));

  filewrite([created, '/builtin/cpp/c_shapes.c'], { ...
    'struct Point { double x; double y; };', ...
    'struct Rect { struct Point origin; double w; double h; };', ...
    'void grow_rect(const struct Rect* in, struct Rect* out)', ...
    '{', ...
    '    out->origin.x = in->origin.x + 1.0;', ...
    '    out->origin.y = in->origin.y + 2.0;', ...
    '    out->w = in->w * 2.0;', ...
    '    out->h = in->h * 3.0;', ...
    '}', ...
    'struct Vec3 { double v[3]; int tag; };', ...
    'void scale_vec(const struct Vec3* in, struct Vec3* out)', ...
    '{', ...
    '    int k;', ...
    '    for (k = 0; k < 3; k++) { out->v[k] = in->v[k] * 2.0; }', ...
    '    out->tag = in->tag + 100;', ...
    '}', ...
    'union Value { double d; int i; };', ...
    'union Value make_val(double x)', ...
    '{', ...
    '    union Value u;', ...
    '    u.d = x * 10.0;', ...
    '    return u;', ...
    '}' });

  ptF = struct('NAME', 'Point', 'FIELDS', ...
    struct('NAME', {'x', 'y'}, 'TYPE', {'double', 'double'}), 'PASS', 'value');
  rectF = struct('NAME', {'origin', 'w', 'h'}, 'TYPE', {'struct', 'double', 'double'}, ...
    'LENGTH', {[], [], []}, 'STRUCT', {ptF, [], []});
  Fr = struct();
  Fr.NELSON_NAME = 'grow_rect'; Fr.NELSON_NAMESPACE = 'Nstmod'; Fr.MODULE_NAME = NAME;
  Fr.SYMBOL = 'grow_rect'; Fr.LANGUAGE = 'c'; Fr.CALLING = 'byval';
  Fr.VARIABLES = struct([]);
  Fr.VARIABLES(1).NAME = 'in'; Fr.VARIABLES(1).TYPE = 'struct'; Fr.VARIABLES(1).MODE = 'input';
  Fr.VARIABLES(1).STRUCT = struct('NAME', 'Rect', 'FIELDS', rectF, 'PASS', 'pointer');
  Fr.VARIABLES(2).NAME = 'out'; Fr.VARIABLES(2).TYPE = 'struct'; Fr.VARIABLES(2).MODE = 'output';
  Fr.VARIABLES(2).STRUCT = struct('NAME', 'Rect', 'FIELDS', rectF, 'PASS', 'pointer');

  vecF = struct('NAME', {'v', 'tag'}, 'TYPE', {'double', 'int32'}, 'LENGTH', {3, []});
  Fv = struct();
  Fv.NELSON_NAME = 'scale_vec'; Fv.NELSON_NAMESPACE = 'Nstmod'; Fv.MODULE_NAME = NAME;
  Fv.SYMBOL = 'scale_vec'; Fv.LANGUAGE = 'c'; Fv.CALLING = 'byval';
  Fv.VARIABLES = struct([]);
  Fv.VARIABLES(1).NAME = 'in'; Fv.VARIABLES(1).TYPE = 'struct'; Fv.VARIABLES(1).MODE = 'input';
  Fv.VARIABLES(1).STRUCT = struct('NAME', 'Vec3', 'FIELDS', vecF, 'PASS', 'pointer');
  Fv.VARIABLES(2).NAME = 'out'; Fv.VARIABLES(2).TYPE = 'struct'; Fv.VARIABLES(2).MODE = 'output';
  Fv.VARIABLES(2).STRUCT = struct('NAME', 'Vec3', 'FIELDS', vecF, 'PASS', 'pointer');

  valF = struct('NAME', {'d', 'i'}, 'TYPE', {'double', 'int32'});
  Fw = struct();
  Fw.NELSON_NAME = 'make_val'; Fw.NELSON_NAMESPACE = 'Nstmod'; Fw.MODULE_NAME = NAME;
  Fw.SYMBOL = 'make_val'; Fw.LANGUAGE = 'c'; Fw.CALLING = 'byval';
  Fw.VARIABLES = struct([]);
  Fw.VARIABLES(1).NAME = 'x'; Fw.VARIABLES(1).TYPE = 'double'; Fw.VARIABLES(1).MODE = 'input'; Fw.VARIABLES(1).STRUCT = [];
  Fw.VARIABLES(2).NAME = 'u'; Fw.VARIABLES(2).TYPE = 'struct'; Fw.VARIABLES(2).MODE = 'output';
  Fw.VARIABLES(2).STRUCT = struct('NAME', 'Value', 'KIND', 'union', 'FIELDS', valF, 'PASS', 'value');

  ngen.gateway([Fr, Fv, Fw], created);

  try
    artifacts = ngen.build(created);
  catch ex
    if startsWith(ex.identifier, 'ngen:toolchainNotFound')
      rmdir(parent, 's');
      return % toolchain absent: skip cleanly
    end
    rethrow(ex);
  end
  assert_istrue(iscell(artifacts));
  gatewayLib = ngen_se_fwd(artifacts{1});
  assert_istrue(isfile(gatewayLib));

  addmodule(created, NAME);
  loaded = true;

  % NESTED struct round trip.
  rin = struct('origin', struct('x', 3.0, 'y', 4.0), 'w', 5.0, 'h', 6.0);
  rout = grow_rect(rin);
  assert_istrue(isstruct(rout));
  assert_istrue(isstruct(rout.origin));
  assert_isequal(rout.origin.x, 4.0);   % 3 + 1
  assert_isequal(rout.origin.y, 6.0);   % 4 + 2
  assert_isequal(rout.w, 10.0);         % 5 * 2
  assert_isequal(rout.h, 18.0);         % 6 * 3

  % ARRAY FIELD round trip.
  vin = struct('v', [1.0, 2.0, 3.0], 'tag', int32(7));
  vout = scale_vec(vin);
  assert_isequal(size(vout.v), [1, 3]);
  assert_isequal(vout.v, [2.0, 4.0, 6.0]);
  assert_isequal(class(vout.tag), 'int32');
  assert_isequal(double(vout.tag), 107);

  % UNION: the meaningful member is the one the native code set.
  u = make_val(2.5);
  assert_istrue(isstruct(u));
  assert_istrue(isfield(u, 'd'));
  assert_istrue(isfield(u, 'i'));
  assert_isequal(u.d, 25.0);            % 2.5 * 10

  removemodule(NAME);
  loaded = false;
  rmdir(parent, 's');
catch ex
  if loaded
    try
      removemodule(NAME);
    catch
    end
  end
  if isdir(parent)
    try
      rmdir(parent, 's');
    catch
    end
  end
  rethrow(ex);
end
%=============================================================================
function p = ngen_se_fwd(p)
  p = strrep(p, '\', '/');
end
%=============================================================================
function f = ngen_se_fun(D, name)
  f = [];
  for k = 1:numel(D)
    if strcmp(D(k).NELSON_NAME, name)
      f = D(k);
      return
    end
  end
  error(['function not found: ', name]);
end
%=============================================================================
function v = ngen_se_var(f, name)
  v = [];
  for k = 1:numel(f.VARIABLES)
    if strcmp(f.VARIABLES(k).NAME, name)
      v = f.VARIABLES(k);
      return
    end
  end
  error(['variable not found: ', name]);
end
%=============================================================================
