%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Tier-2 build test for the Phase 2 type expansion: generate a builtin whose
% FUNCTIONS mix representative NEW types (logical, single, int64, uint32,
% dcomplex) as scalars, plus a single_array, author matching native C++ symbols,
% then ngen.build -> load -> call -> assert the native results. This is the real
% proof that the generated C++ for the new types COMPILES, LOADS and RUNS.
%
% Gated on toolchain availability exactly like the other build tests:
% ngen.build raises ngen:toolchainNotFound when cmake or the Nelson
% import libs (or Eigen headers) are absent; the test then skips cleanly.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
NAME = 'nttypes';
parent = ngen_tt_fwd([tempdir(), 'ngen_tt_', createGUID()]);
loaded = false;
try
  mkdir(parent);
  created = ngen_tt_fwd(ngen.module(NAME, parent, 'Kind', 'builtin'));

  % (1) scalar mix: logical, single, int64, uint32, dcomplex. Native C++ so it
  % can use <complex>. Nelson typedefs (logical=uint8_t, single=float, ...) are
  % spelled with their standard-C equivalents; extern "C" links by symbol name
  % and the ABI matches.
  filewrite([created, '/builtin/cpp/nt_scalar.cpp'], { ...
    '#include <complex>', ...
    '#include <cstdint>', ...
    'extern "C" int nt_scalar(', ...
    '    unsigned char *L, float *S, int64_t *I, uint32_t *U, std::complex<double> *C,', ...
    '    unsigned char *RL, float *RS, int64_t *RI, uint32_t *RU, std::complex<double> *RC)', ...
    '{', ...
    '    *RL = (*L) ? 0 : 1;', ...
    '    *RS = (*S) * 2.0f;', ...
    '    *RI = (*I) + 1;', ...
    '    *RU = (*U) + 1u;', ...
    '    *RC = std::complex<double>(C->real() + 1.0, C->imag() + 2.0);', ...
    '    return 0;', ...
    '}' });

  % (2) array: single_array element-wise doubling (proves the flat array path
  % and the singleMatrix2d output factory).
  filewrite([created, '/builtin/cpp/nt_sarray.cpp'], { ...
    'extern "C" int nt_sarray(const float *X, float *Y)', ...
    '{', ...
    '    for (int i = 0; i < 4; i++) { Y[i] = X[i] * 2.0f; }', ...
    '    return 0;', ...
    '}' });

  F = struct([]);
  F(1).NELSON_NAME = [NAME, '_scalar'];
  F(1).NELSON_NAMESPACE = 'Nttypes';
  F(1).MODULE_NAME = NAME;
  F(1).SYMBOL = 'nt_scalar';
  F(1).LANGUAGE = 'c';
  F(1).VARIABLES = struct([]);
  F(1).VARIABLES(1).NAME = 'L'; F(1).VARIABLES(1).TYPE = 'logical';  F(1).VARIABLES(1).MODE = 'input';
  F(1).VARIABLES(2).NAME = 'S'; F(1).VARIABLES(2).TYPE = 'single';   F(1).VARIABLES(2).MODE = 'input';
  F(1).VARIABLES(3).NAME = 'I'; F(1).VARIABLES(3).TYPE = 'int64';    F(1).VARIABLES(3).MODE = 'input';
  F(1).VARIABLES(4).NAME = 'U'; F(1).VARIABLES(4).TYPE = 'uint32';   F(1).VARIABLES(4).MODE = 'input';
  F(1).VARIABLES(5).NAME = 'C'; F(1).VARIABLES(5).TYPE = 'dcomplex'; F(1).VARIABLES(5).MODE = 'input';
  F(1).VARIABLES(6).NAME = 'RL'; F(1).VARIABLES(6).TYPE = 'logical';  F(1).VARIABLES(6).MODE = 'output';
  F(1).VARIABLES(7).NAME = 'RS'; F(1).VARIABLES(7).TYPE = 'single';   F(1).VARIABLES(7).MODE = 'output';
  F(1).VARIABLES(8).NAME = 'RI'; F(1).VARIABLES(8).TYPE = 'int64';    F(1).VARIABLES(8).MODE = 'output';
  F(1).VARIABLES(9).NAME = 'RU'; F(1).VARIABLES(9).TYPE = 'uint32';   F(1).VARIABLES(9).MODE = 'output';
  F(1).VARIABLES(10).NAME = 'RC'; F(1).VARIABLES(10).TYPE = 'dcomplex'; F(1).VARIABLES(10).MODE = 'output';

  F(2).NELSON_NAME = [NAME, '_sarray'];
  F(2).NELSON_NAMESPACE = 'Nttypes';
  F(2).MODULE_NAME = NAME;
  F(2).SYMBOL = 'nt_sarray';
  F(2).LANGUAGE = 'c';
  F(2).VARIABLES = struct([]);
  F(2).VARIABLES(1).NAME = 'X'; F(2).VARIABLES(1).TYPE = 'single_array'; F(2).VARIABLES(1).MODE = 'input';
  F(2).VARIABLES(1).DIMENSION_M = 2; F(2).VARIABLES(1).DIMENSION_N = 2; F(2).VARIABLES(1).NO_DIMENSIONS_CHECK = true;
  F(2).VARIABLES(2).NAME = 'Y'; F(2).VARIABLES(2).TYPE = 'single_array'; F(2).VARIABLES(2).MODE = 'output';
  F(2).VARIABLES(2).DIMENSION_M = 2; F(2).VARIABLES(2).DIMENSION_N = 2;

  ngen.gateway(F, created);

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
  assert_istrue(isfile(artifacts{1}));

  addmodule(created, NAME);
  loaded = true;

  [rl, rs, ri, ru, rc] = nttypes_scalar(true, single(2.5), int64(10), uint32(7), 3 + 4i);
  assert_isequal(class(rl), 'logical');
  assert_isequal(rl, false);
  assert_isequal(class(rs), 'single');
  assert_isequal(rs, single(5));
  assert_isequal(class(ri), 'int64');
  assert_isequal(ri, int64(11));
  assert_isequal(class(ru), 'uint32');
  assert_isequal(ru, uint32(8));
  assert_isequal(real(rc), 4);
  assert_isequal(imag(rc), 6);

  Y = nttypes_sarray(single([1 2; 3 4]));
  assert_isequal(class(Y), 'single');
  assert_isequal(Y, single([2 4; 6 8]));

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
function p = ngen_tt_fwd(p)
  p = strrep(p, '\', '/');
end
%=============================================================================
