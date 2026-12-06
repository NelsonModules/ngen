%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen inferred dimensions. A VARIABLE carrying a COUNTOF field is a length
% parameter inferred from a companion array's element count: it becomes a
% generated local (n = <companion>.elementCount()) forwarded to the native call,
% NOT a Nelson input, so nargincheck drops by one. A dimension expression may
% also reference count_of(<companion>). ngen.fromheader 'InferDimensions'
% recognizes the pointer+length idiom f(const double* x, int n). A tier-2 gated
% build drives a real inferred-length function from Nelson (vector only).
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
% (1) GATEWAY: an inferred length (COUNTOF) becomes a local and drops one input.
work = ngen_ddfwd([tempdir(), 'ngen_dd_', createGUID()]);
mkdir(work);
try
  F = struct();
  F.NELSON_NAME = 'vsum'; F.NELSON_NAMESPACE = 'Dm'; F.MODULE_NAME = 'dm';
  F.SYMBOL = 'c_vsum'; F.LANGUAGE = 'c'; F.CALLING = 'byval';
  F.VARIABLES = struct([]);
  F.VARIABLES(1).NAME = 'x';      F.VARIABLES(1).TYPE = 'double_array'; F.VARIABLES(1).MODE = 'input';  F.VARIABLES(1).COUNTOF = [];
  F.VARIABLES(2).NAME = 'n';      F.VARIABLES(2).TYPE = 'integer';      F.VARIABLES(2).MODE = 'input';  F.VARIABLES(2).COUNTOF = 'x';
  F.VARIABLES(3).NAME = 'result'; F.VARIABLES(3).TYPE = 'double';       F.VARIABLES(3).MODE = 'output'; F.VARIABLES(3).COUNTOF = [];
  ngen.gateway(F, work);
  cpp = fileread([work, '/vsumBuiltin.cpp']);
  gw = fileread([work, '/Gateway.cpp']);

  % nargin dropped by one: only x is a Nelson input.
  assert_istrue(contains(cpp, 'nargincheck(argIn, 1, 1);'));
  % The length is a generated local from the companion array element count.
  assert_istrue(contains(cpp, '// INFERRED DIMENSIONS (from a companion array element count)'));
  assert_istrue(contains(cpp, 'int n_value = (int)x.elementCount();'));
  assert_istrue(contains(cpp, 'int* n_ptr = &n_value;'));
  % Forwarded to the native call exactly like an ordinary scalar input (by value).
  assert_istrue(contains(cpp, 'c_vsum ( x_ptr, *n_ptr);'));
  assert_istrue(contains(cpp, 'extern double c_vsum (const double *X, int N);'));
  % n is not read from argIn.
  assert_isfalse(contains(cpp, 'ArrayOf n = argIn'));
  % Gateway table nargin is the reduced fixed count (1), not -1.
  assert_istrue(contains(gw, ', 1, 1, CPP_BUILTIN }'));
  rmdir(work, 's');
catch ex
  if isdir(work), rmdir(work, 's'); end
  rethrow(ex);
end
%=============================================================================
% (2) A dimension expression may reference count_of(<companion>): an output array
% sized by the companion element count resolves to <companion>.elementCount().
work = ngen_ddfwd([tempdir(), 'ngen_ddco_', createGUID()]);
mkdir(work);
try
  G = struct();
  G.NELSON_NAME = 'scale'; G.NELSON_NAMESPACE = 'Dm'; G.MODULE_NAME = 'dm';
  G.SYMBOL = 'c_scale'; G.LANGUAGE = 'c'; G.CALLING = 'byval';
  G.VARIABLES = struct([]);
  G.VARIABLES(1).NAME = 'x'; G.VARIABLES(1).TYPE = 'double_array'; G.VARIABLES(1).MODE = 'input';  G.VARIABLES(1).COUNTOF = []; G.VARIABLES(1).DIMENSION_M = []; G.VARIABLES(1).DIMENSION_N = [];
  G.VARIABLES(2).NAME = 'n'; G.VARIABLES(2).TYPE = 'integer';      G.VARIABLES(2).MODE = 'input';  G.VARIABLES(2).COUNTOF = 'x'; G.VARIABLES(2).DIMENSION_M = []; G.VARIABLES(2).DIMENSION_N = [];
  G.VARIABLES(3).NAME = 'y'; G.VARIABLES(3).TYPE = 'double_array'; G.VARIABLES(3).MODE = 'output'; G.VARIABLES(3).COUNTOF = []; G.VARIABLES(3).DIMENSION_M = 1; G.VARIABLES(3).DIMENSION_N = 'count_of(x)';
  ngen.gateway(G, work);
  cpp = fileread([work, '/scaleBuiltin.cpp']);
  % count_of(x) resolves to x.elementCount() in the output allocation.
  assert_istrue(contains(cpp, 'ArrayOf::doubleMatrix2d((indexType)1, (indexType)x.elementCount());'));
  assert_isfalse(contains(cpp, 'count_of'));
  rmdir(work, 's');
catch ex
  if isdir(work), rmdir(work, 's'); end
  rethrow(ex);
end
%=============================================================================
% (3) ngen.fromheader recognizes f(const double* x, int n): with
% 'InferDimensions' n is bound COUNTOF x (not a separate input); by default the
% historical link (x.DIMENSION_N = 'n', n stays an input) is kept unchanged.
hdr = ngen_ddfwd([tempdir(), 'ngen_dd_', createGUID(), '.h']);
try
  filewrite(hdr, { ...
    'double dim_after(const double* x, int n);', ...
    'void dim_none(const double* z);' });

  % default: byte-compatible historical behavior.
  D0 = ngen.fromheader(hdr, 'Module', 'dim');
  fa = ngen_dd_fun(D0, 'dim_after');
  vx = ngen_dd_var(fa, 'x');
  vn = ngen_dd_var(fa, 'n');
  assert_isequal(vx.DIMENSION_N, 'n');
  assert_isfalse(isfield(vx, 'COUNTOF') && ~isempty(vx.COUNTOF));
  assert_isfalse(isfield(vn, 'COUNTOF') && ~isempty(vn.COUNTOF));

  % opt-in: n bound as the inferred length of x.
  D1 = ngen.fromheader(hdr, 'Module', 'dim', 'InferDimensions', true);
  fa = ngen_dd_fun(D1, 'dim_after');
  vx = ngen_dd_var(fa, 'x');
  vn = ngen_dd_var(fa, 'n');
  assert_isequal(vn.COUNTOF, 'x');            % length inferred from x
  assert_istrue(isempty(vx.DIMENSION_N));      % array length is now free
  % An unambiguous single pointer with no size driver is left as today.
  fz = ngen_dd_fun(D1, 'dim_none');
  vz = ngen_dd_var(fz, 'z');
  assert_isfalse(isfield(vz, 'COUNTOF') && ~isempty(vz.COUNTOF));

  delete(hdr);
catch ex
  if isfile(hdr), delete(hdr); end
  rethrow(ex);
end
%=============================================================================
% (4) TIER-2 GATED BUILD: a real inferred-length builtin driven from Nelson with
% only the vector (no length). Skips cleanly with no toolchain.
NAME = 'ddbuild';
parent = ngen_ddfwd([tempdir(), 'ngen_ddbuild_', createGUID()]);
loaded = false;
try
  mkdir(parent);
  created = ngen_ddfwd(ngen.module(NAME, parent, 'Kind', 'builtin'));

  % Native symbols: sum of the first n elements, and an element-wise doubling
  % into a caller-sized output buffer.
  filewrite([created, '/builtin/cpp/c_dd.c'], { ...
    'double c_vsum(const double *x, int n)', ...
    '{', ...
    '    double s = 0.0; int i;', ...
    '    for (i = 0; i < n; i++) { s += x[i]; }', ...
    '    return s;', ...
    '}', ...
    'void c_scale(const double *x, int n, double *y)', ...
    '{', ...
    '    int i;', ...
    '    for (i = 0; i < n; i++) { y[i] = x[i] * 2.0; }', ...
    '}' });

  % vsum: inferred length, scalar return.
  Fs = struct();
  Fs.NELSON_NAME = [NAME, '_vsum']; Fs.NELSON_NAMESPACE = 'Ddbuild'; Fs.MODULE_NAME = NAME;
  Fs.SYMBOL = 'c_vsum'; Fs.LANGUAGE = 'c'; Fs.CALLING = 'byval';
  Fs.VARIABLES = struct([]);
  Fs.VARIABLES(1).NAME = 'x';      Fs.VARIABLES(1).TYPE = 'double_array'; Fs.VARIABLES(1).MODE = 'input';  Fs.VARIABLES(1).COUNTOF = []; Fs.VARIABLES(1).DIMENSION_M = []; Fs.VARIABLES(1).DIMENSION_N = [];
  Fs.VARIABLES(2).NAME = 'n';      Fs.VARIABLES(2).TYPE = 'integer';      Fs.VARIABLES(2).MODE = 'input';  Fs.VARIABLES(2).COUNTOF = 'x'; Fs.VARIABLES(2).DIMENSION_M = []; Fs.VARIABLES(2).DIMENSION_N = [];
  Fs.VARIABLES(3).NAME = 'result'; Fs.VARIABLES(3).TYPE = 'double';       Fs.VARIABLES(3).MODE = 'output'; Fs.VARIABLES(3).COUNTOF = []; Fs.VARIABLES(3).DIMENSION_M = []; Fs.VARIABLES(3).DIMENSION_N = [];

  % scale: inferred length + an output sized by count_of(x).
  Fc = struct();
  Fc.NELSON_NAME = [NAME, '_scale']; Fc.NELSON_NAMESPACE = 'Ddbuild'; Fc.MODULE_NAME = NAME;
  Fc.SYMBOL = 'c_scale'; Fc.LANGUAGE = 'c'; Fc.CALLING = 'byval';
  Fc.VARIABLES = struct([]);
  Fc.VARIABLES(1).NAME = 'x'; Fc.VARIABLES(1).TYPE = 'double_array'; Fc.VARIABLES(1).MODE = 'input';  Fc.VARIABLES(1).COUNTOF = []; Fc.VARIABLES(1).DIMENSION_M = []; Fc.VARIABLES(1).DIMENSION_N = [];
  Fc.VARIABLES(2).NAME = 'n'; Fc.VARIABLES(2).TYPE = 'integer';      Fc.VARIABLES(2).MODE = 'input';  Fc.VARIABLES(2).COUNTOF = 'x'; Fc.VARIABLES(2).DIMENSION_M = []; Fc.VARIABLES(2).DIMENSION_N = [];
  Fc.VARIABLES(3).NAME = 'y'; Fc.VARIABLES(3).TYPE = 'double_array'; Fc.VARIABLES(3).MODE = 'output'; Fc.VARIABLES(3).COUNTOF = []; Fc.VARIABLES(3).DIMENSION_M = 1; Fc.VARIABLES(3).DIMENSION_N = 'count_of(x)';

  D = [Fs, Fc];
  ngen.gateway(D, created);

  try
    artifacts = ngen.build(created);
  catch ex
    if startsWith(ex.identifier, 'ngen:toolchainNotFound')
      rmdir(parent, 's');
      return % toolchain absent: skip cleanly
    end
    rethrow(ex);
  end
  assert_istrue(isfile(ngen_ddfwd(artifacts{1})));

  addmodule(created, NAME);
  loaded = true;
  % Pass ONLY the vector - the length is inferred from its element count.
  assert_isequal(double(ddbuild_vsum([1 2 3 4])), 10);
  assert_isequal(double(ddbuild_vsum([5])), 5);
  assert_isequal(double(ddbuild_vsum([1.5 2.5])), 4);
  % scale: output sized by count_of(x), driven with the vector alone.
  y = ddbuild_scale([1 2 3 4]);
  assert_isequal(size(y), [1, 4]);
  assert_isequal(y, [2 4 6 8]);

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
function f = ngen_dd_fun(D, nelsonName)
  f = [];
  for k = 1:numel(D)
    if strcmp(D(k).NELSON_NAME, nelsonName)
      f = D(k);
      return
    end
  end
  error(['function not found: ', nelsonName]);
end
%=============================================================================
function v = ngen_dd_var(f, varName)
  v = [];
  for k = 1:numel(f.VARIABLES)
    if strcmp(f.VARIABLES(k).NAME, varName)
      v = f.VARIABLES(k);
      return
    end
  end
  error(['variable not found: ', varName]);
end
%=============================================================================
function p = ngen_ddfwd(p)
  p = strrep(p, '\', '/');
end
%=============================================================================
