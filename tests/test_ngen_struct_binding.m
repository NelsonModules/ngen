%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Transparent struct binding: a C struct of FLAT SCALAR fields (passed by
% pointer 'const Config*' / 'Config*', or returned by value) mapped to a Nelson
% scalar struct, marshalled FIELD-BY-FIELD. This is the SWIG-level record
% capability that lets ngen wrap a C API taking/returning a config struct:
%   void config_scale(const Config* in, Config* out);  // in-struct, out-struct
%   Point make_point(double x, double y);              // struct returned byval
%
% (1) Gateway generation: assert the generated builtin source carries the C
%     struct definition and the per-field read (input) / write-back (output)
%     marshalling.
% (2) A GATED BUILD test: scaffold a builtin module, author a real C source with
%     a struct-taking function, build it, load it and drive it from Nelson end
%     to end. Skips cleanly when the toolchain is absent.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
% (1) Gateway generation: struct input (const Config*), struct output (Config*),
%     struct returned by value (Point).
%=============================================================================
dest = strrep([tempdir(), 'ngen_struct_', createGUID()], '\', '/');
try
  mkdir(dest);

  fieldsCfg = struct('NAME', {'gain', 'offset', 'enabled'}, ...
    'TYPE', {'double', 'int32', 'logical'});

  % void config_scale(const Config* in, Config* out)
  Fscale = struct();
  Fscale.NELSON_NAME = 'config_scale'; Fscale.NELSON_NAMESPACE = ''; Fscale.MODULE_NAME = 'cfglib';
  Fscale.SYMBOL = 'config_scale'; Fscale.LANGUAGE = 'c'; Fscale.CALLING = 'byval';
  Fscale.VARIABLES = struct([]);
  Fscale.VARIABLES(1).NAME = 'in'; Fscale.VARIABLES(1).TYPE = 'struct'; Fscale.VARIABLES(1).MODE = 'input';
  Fscale.VARIABLES(1).STRUCT = struct('NAME', 'Config', 'FIELDS', fieldsCfg, 'PASS', 'pointer');
  Fscale.VARIABLES(2).NAME = 'out'; Fscale.VARIABLES(2).TYPE = 'struct'; Fscale.VARIABLES(2).MODE = 'output';
  Fscale.VARIABLES(2).STRUCT = struct('NAME', 'Config', 'FIELDS', fieldsCfg, 'PASS', 'pointer');

  % Point make_point(double x, double y) : struct returned BY VALUE.
  fieldsPt = struct('NAME', {'x', 'y'}, 'TYPE', {'double', 'double'});
  Fmake = struct();
  Fmake.NELSON_NAME = 'make_point'; Fmake.NELSON_NAMESPACE = ''; Fmake.MODULE_NAME = 'cfglib';
  Fmake.SYMBOL = 'make_point'; Fmake.LANGUAGE = 'c'; Fmake.CALLING = 'byval';
  Fmake.VARIABLES = struct([]);
  Fmake.VARIABLES(1).NAME = 'x'; Fmake.VARIABLES(1).TYPE = 'double'; Fmake.VARIABLES(1).MODE = 'input'; Fmake.VARIABLES(1).STRUCT = [];
  Fmake.VARIABLES(2).NAME = 'y'; Fmake.VARIABLES(2).TYPE = 'double'; Fmake.VARIABLES(2).MODE = 'input'; Fmake.VARIABLES(2).STRUCT = [];
  Fmake.VARIABLES(3).NAME = 'p'; Fmake.VARIABLES(3).TYPE = 'struct'; Fmake.VARIABLES(3).MODE = 'output';
  Fmake.VARIABLES(3).STRUCT = struct('NAME', 'Point', 'FIELDS', fieldsPt, 'PASS', 'value');

  ngen.gateway([Fscale, Fmake], dest);

  cppScale = fileread([dest, '/config_scaleBuiltin.cpp']);
  % The C struct definition is emitted once into the builtin source.
  assert_istrue(contains(cppScale, 'typedef struct Config'));
  assert_istrue(contains(cppScale, '    double gain;'));
  assert_istrue(contains(cppScale, '    int32 offset;'));
  assert_istrue(contains(cppScale, '    logical enabled;'));
  assert_istrue(contains(cppScale, '} Config;'));
  % Extern signature: const-pointer input, pointer output.
  assert_istrue(contains(cppScale, 'extern void config_scale (const Config *IN, Config *OUT);'));
  % Input read: validate scalar struct, then read each field into the C struct.
  assert_istrue(contains(cppScale, 'if (!in.isStruct() || !in.isScalar())'));
  assert_istrue(contains(cppScale, 'Config in_cstruct;'));
  assert_istrue(contains(cppScale, 'ArrayOf in_field_gain = in.field("gain");'));
  assert_istrue(contains(cppScale, 'in_cstruct.gain = (double)in_field_gain.asDoubleScalar();'));
  assert_istrue(contains(cppScale, 'in_cstruct.offset = (int32)in_field_offset.asInt32Scalar();'));
  assert_istrue(contains(cppScale, 'in_cstruct.enabled = (logical)in_field_enabled.asLogicalScalar();'));
  % Output C struct declared before the call, filled through a pointer.
  assert_istrue(contains(cppScale, 'Config out_cstruct{};'));
  assert_istrue(contains(cppScale, 'config_scale ( &in_cstruct, &out_cstruct);'));
  % Output write-back: build a Nelson scalar struct from the filled C struct.
  assert_istrue(contains(cppScale, 'out_fieldnames.push_back("gain");'));
  assert_istrue(contains(cppScale, 'out_fieldvalues.push_back(ArrayOf::doubleScalar(out_cstruct.gain));'));
  assert_istrue(contains(cppScale, 'out_fieldvalues.push_back(ArrayOf::int32Scalar(out_cstruct.offset));'));
  assert_istrue(contains(cppScale, 'out_fieldvalues.push_back(ArrayOf::logicalScalar(out_cstruct.enabled));'));
  assert_istrue(contains(cppScale, 'ArrayOf out_output = ArrayOf::structScalar(out_fieldnames, out_fieldvalues);'));

  cppMake = fileread([dest, '/make_pointBuiltin.cpp']);
  % Struct returned by value: the native return type is the C struct name and the
  % value is captured by assignment into the pre-declared C struct.
  assert_istrue(contains(cppMake, 'typedef struct Point'));
  assert_istrue(contains(cppMake, 'extern Point make_point ( double X, double Y);'));
  assert_istrue(contains(cppMake, 'Point p_cstruct{};'));
  assert_istrue(contains(cppMake, 'p_cstruct = make_point ( *x_ptr, *y_ptr);'));
  assert_istrue(contains(cppMake, 'ArrayOf p_output = ArrayOf::structScalar(p_fieldnames, p_fieldvalues);'));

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
% (2) ngen.fromheader recognizes a transparent struct parameter / return from a
%     DEFINED struct captured in report.structs (python backend). Skips cleanly
%     when the python/pycparser backend is unavailable (falls back to the .m
%     parser, which does not capture struct bodies).
%=============================================================================
hdr = [tempdir(), 'ngen_struct_hdr_', createGUID(), '.h'];
try
  filewrite(hdr, { ...
    'typedef struct Config { double gain; int offset; } Config;', ...
    'void config_scale(const Config* in, Config* out);', ...
    'struct Point { double x; double y; };', ...
    'struct Point make_point(double x, double y);' });

  [D, report] = ngen.fromheader(hdr, 'Module', 'cfg', 'Backend', 'auto');
  if strcmp(report.backend, 'python')
    % Both functions bind field-by-field; nothing stubs.
    assert_isequal(report.descriptorCount, 2);
    assert_isequal(report.stubCount, 0);
    % report.structs carries the captured struct declarations.
    assert_istrue(numel(report.structs) >= 2);

    % config_scale: const Config* -> struct input; Config* -> struct in_out.
    fs = ngen_st_fun(D, 'config_scale');
    vin = ngen_st_var(fs, 'in');
    assert_isequal(vin.TYPE, 'struct');
    assert_isequal(vin.MODE, 'input');
    assert_isequal(vin.STRUCT.NAME, 'Config');
    assert_isequal(vin.STRUCT.PASS, 'pointer');
    assert_isequal(numel(vin.STRUCT.FIELDS), 2);
    assert_isequal(vin.STRUCT.FIELDS(1).NAME, 'gain');
    assert_isequal(vin.STRUCT.FIELDS(1).TYPE, 'double');
    assert_isequal(vin.STRUCT.FIELDS(2).NAME, 'offset');
    assert_isequal(vin.STRUCT.FIELDS(2).TYPE, 'int32');
    vout = ngen_st_var(fs, 'out');
    assert_isequal(vout.TYPE, 'struct');
    assert_isequal(vout.MODE, 'in_out');   % non-const pointer heuristic

    % make_point: returns a Point struct BY VALUE -> struct output (PASS value).
    fm = ngen_st_fun(D, 'make_point');
    vr = ngen_st_var(fm, 'make_point_result');
    assert_isequal(vr.TYPE, 'struct');
    assert_isequal(vr.MODE, 'output');
    assert_isequal(vr.STRUCT.NAME, 'Point');
    assert_isequal(vr.STRUCT.PASS, 'value');

    % The bound descriptors generate a real gateway source with the struct
    % definition and marshalling.
    gdest = strrep([tempdir(), 'ngen_struct_fh_', createGUID()], '\', '/');
    mkdir(gdest);
    ngen.gateway(D, gdest);
    cppFh = fileread([gdest, '/config_scaleBuiltin.cpp']);
    assert_istrue(contains(cppFh, 'typedef struct Config'));
    assert_istrue(contains(cppFh, 'ArrayOf::structScalar'));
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
% (3) GATED BUILD: a real struct-taking C library, built into a builtin module,
%     loaded and driven from Nelson end to end.
%=============================================================================
NAME = 'stmod';
parent = ngen_st_fwd([tempdir(), 'ngen_stb_', createGUID()]);
loaded = false;
try
  mkdir(parent);
  created = ngen_st_fwd(ngen.module(NAME, parent, 'Kind', 'builtin'));

  % Author a real C source with a struct-in/struct-out function and a
  % struct-returning function. The struct layouts (double + int) match the
  % ngen-generated C struct definitions field-for-field.
  filewrite([created, '/builtin/cpp/c_config.c'], { ...
    'struct Config { double gain; int offset; };', ...
    'void config_scale(const struct Config* in, struct Config* out)', ...
    '{', ...
    '    out->gain = in->gain * 2.0;', ...
    '    out->offset = in->offset + 10;', ...
    '}', ...
    'struct Point { double x; double y; };', ...
    'struct Point make_point(double x, double y)', ...
    '{', ...
    '    struct Point p;', ...
    '    p.x = x;', ...
    '    p.y = y;', ...
    '    return p;', ...
    '}' });

  % config_scale(const Config* in, Config* out): int + double fields only, so
  % the C ABI is unambiguous ('int' == ngen 'int32').
  fields2 = struct('NAME', {'gain', 'offset'}, 'TYPE', {'double', 'int32'});
  Fs = struct();
  Fs.NELSON_NAME = 'config_scale'; Fs.NELSON_NAMESPACE = 'Stmod'; Fs.MODULE_NAME = NAME;
  Fs.SYMBOL = 'config_scale'; Fs.LANGUAGE = 'c'; Fs.CALLING = 'byval';
  Fs.VARIABLES = struct([]);
  Fs.VARIABLES(1).NAME = 'in'; Fs.VARIABLES(1).TYPE = 'struct'; Fs.VARIABLES(1).MODE = 'input';
  Fs.VARIABLES(1).STRUCT = struct('NAME', 'Config', 'FIELDS', fields2, 'PASS', 'pointer');
  Fs.VARIABLES(2).NAME = 'out'; Fs.VARIABLES(2).TYPE = 'struct'; Fs.VARIABLES(2).MODE = 'output';
  Fs.VARIABLES(2).STRUCT = struct('NAME', 'Config', 'FIELDS', fields2, 'PASS', 'pointer');

  % make_point(double, double) -> Point (returned by value).
  fieldsP = struct('NAME', {'x', 'y'}, 'TYPE', {'double', 'double'});
  Fp = struct();
  Fp.NELSON_NAME = 'make_point'; Fp.NELSON_NAMESPACE = 'Stmod'; Fp.MODULE_NAME = NAME;
  Fp.SYMBOL = 'make_point'; Fp.LANGUAGE = 'c'; Fp.CALLING = 'byval';
  Fp.VARIABLES = struct([]);
  Fp.VARIABLES(1).NAME = 'x'; Fp.VARIABLES(1).TYPE = 'double'; Fp.VARIABLES(1).MODE = 'input'; Fp.VARIABLES(1).STRUCT = [];
  Fp.VARIABLES(2).NAME = 'y'; Fp.VARIABLES(2).TYPE = 'double'; Fp.VARIABLES(2).MODE = 'input'; Fp.VARIABLES(2).STRUCT = [];
  Fp.VARIABLES(3).NAME = 'p'; Fp.VARIABLES(3).TYPE = 'struct'; Fp.VARIABLES(3).MODE = 'output';
  Fp.VARIABLES(3).STRUCT = struct('NAME', 'Point', 'FIELDS', fieldsP, 'PASS', 'value');

  ngen.gateway([Fs, Fp], created);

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
  assert_isequal(numel(artifacts), 1);
  gatewayLib = ngen_st_fwd(artifacts{1});
  assert_istrue(isfile(gatewayLib));

  % Load the freshly built module and drive the struct binding for real.
  addmodule(created, NAME);
  loaded = true;

  cfg = struct('gain', 2.5, 'offset', int32(7));
  outCfg = config_scale(cfg);
  assert_istrue(isstruct(outCfg));
  assert_isequal(class(outCfg.gain), 'double');
  assert_isequal(outCfg.gain, 5.0);          % 2.5 * 2.0
  assert_isequal(class(outCfg.offset), 'int32');
  assert_isequal(double(outCfg.offset), 17); % 7 + 10

  pt = make_point(3.0, -4.0);
  assert_istrue(isstruct(pt));
  assert_isequal(pt.x, 3.0);
  assert_isequal(pt.y, -4.0);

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
function p = ngen_st_fwd(p)
  p = strrep(p, '\', '/');
end
%=============================================================================
function f = ngen_st_fun(D, name)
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
function v = ngen_st_var(f, name)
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
