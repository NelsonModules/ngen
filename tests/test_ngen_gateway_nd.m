%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% N-D arrays in the gateway (roadmap Phase 2.6). An optional DIMENSIONS field on
% a VARIABLE builds an N-dimensional Dimensions object (all entries); a variable
% that keeps the 2-D DIMENSION_M / DIMENSION_N pair is emitted UNCHANGED.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
LF = char(10);
% --------------------------------------------------------------- (1) N-D emit
% A 3-D input (dimension-checked) and a 3-D output.
F = struct();
F.NELSON_NAME = 'nd_gen'; F.NELSON_NAMESPACE = 'Nd'; F.MODULE_NAME = 'nd';
F.SYMBOL = 'ndgen'; F.LANGUAGE = 'c';
F.VARIABLES = struct([]);
F.VARIABLES(1).NAME = 'A'; F.VARIABLES(1).TYPE = 'double_array'; F.VARIABLES(1).MODE = 'input';
F.VARIABLES(1).DIMENSIONS = {2, 3, 4};
F.VARIABLES(2).NAME = 'R'; F.VARIABLES(2).TYPE = 'double_array'; F.VARIABLES(2).MODE = 'output';
F.VARIABLES(2).DIMENSIONS = {2, 3, 4};

dir_dest = [tempdir(), 'test_ngen_nd_', createGUID()];
try
  mkdir(dir_dest);
  ngen.gateway(F, dir_dest);
  cpp = fileread([dir_dest, '/nd_genBuiltin.cpp']);
  % N-D output: an N-dimensional Dimensions object with ALL three dims, and an
  % element-count that is the product of all three.
  assert_istrue(contains(cpp, 'ArrayOf R_output(NLS_DOUBLE, Dimensions({(indexType)2, (indexType)3, (indexType)4}), (void*)R_output_ptr);'));
  assert_istrue(contains(cpp, 'ArrayOf::allocateArrayOf(NLS_DOUBLE, (indexType)2 * (indexType)3 * (indexType)4, stringVector(), true);'));
  % N-D input dimension check: expected shape from an N-dimensional Dimensions.
  assert_istrue(contains(cpp, 'Dimensions dimsA_expected({(indexType)2, (indexType)3, (indexType)4});'));
  % No 2-D matrix factory is used for the N-D case.
  assert_isfalse(contains(cpp, 'doubleMatrix2d'));
  rmdir(dir_dest, 's');
catch ex
  if isdir(dir_dest), rmdir(dir_dest, 's'); end
  rethrow(ex);
end

% --------------------------------------------------- (2) N-D symbolic dims emit
% Dimension expressions (native variable dereferences) flow through verbatim,
% proving the per-dimension mechanism is not limited to literals.
G = F;
G.NELSON_NAME = 'nd_sym'; G.SYMBOL = 'ndsym';
G.VARIABLES(2).DIMENSIONS = {'*M_ptr', '*N_ptr', '*P_ptr'};
G.VARIABLES(1).DIMENSIONS = {'*M_ptr', '*N_ptr', '*P_ptr'};
dir_dest = [tempdir(), 'test_ngen_nd_', createGUID()];
try
  mkdir(dir_dest);
  ngen.gateway(G, dir_dest);
  cpp = fileread([dir_dest, '/nd_symBuiltin.cpp']);
  assert_istrue(contains(cpp, 'Dimensions({(indexType)*M_ptr, (indexType)*N_ptr, (indexType)*P_ptr})'));
  rmdir(dir_dest, 's');
catch ex
  if isdir(dir_dest), rmdir(dir_dest, 's'); end
  rethrow(ex);
end

% ------------------------------------------------- (3) 2-D path byte-identical
% A variable with DIMENSION_M / DIMENSION_N and NO DIMENSIONS is emitted exactly
% as before: the doubleMatrix2d factory, no N-D Dimensions vector ctor.
H = struct();
H.NELSON_NAME = 'nd_2d'; H.NELSON_NAMESPACE = 'Nd'; H.MODULE_NAME = 'nd';
H.SYMBOL = 'nd2d'; H.LANGUAGE = 'c';
H.VARIABLES = struct([]);
H.VARIABLES(1).NAME = 'A'; H.VARIABLES(1).TYPE = 'double_array'; H.VARIABLES(1).MODE = 'input';
H.VARIABLES(1).DIMENSION_M = 2; H.VARIABLES(1).DIMENSION_N = 3; H.VARIABLES(1).NO_DIMENSIONS_CHECK = true;
H.VARIABLES(2).NAME = 'R'; H.VARIABLES(2).TYPE = 'double_array'; H.VARIABLES(2).MODE = 'output';
H.VARIABLES(2).DIMENSION_M = 2; H.VARIABLES(2).DIMENSION_N = 3;
dir_dest = [tempdir(), 'test_ngen_nd_', createGUID()];
try
  mkdir(dir_dest);
  ngen.gateway(H, dir_dest);
  cpp = fileread([dir_dest, '/nd_2dBuiltin.cpp']);
  assert_istrue(contains(cpp, 'ArrayOf R_output = ArrayOf::doubleMatrix2d((indexType)2, (indexType)3);'));
  assert_isfalse(contains(cpp, 'Dimensions({'));
  rmdir(dir_dest, 's');
catch ex
  if isdir(dir_dest), rmdir(dir_dest, 's'); end
  rethrow(ex);
end

% ----------------------------------------------------- (4) gated 3-D build
% Prove a 3-D case actually COMPILES, LOADS and RUNS. Gated on toolchain exactly
% like the other build tests (skips cleanly on ngen:toolchainNotFound).
NAME = 'ndbuild';
parent = strrep([tempdir(), 'ngen_nd_', createGUID()], '\', '/');
loaded = false;
try
  mkdir(parent);
  created = strrep(ngen.module(NAME, parent, 'Kind', 'builtin'), '\', '/');

  % Native symbol: element-wise doubling over the 2x3x4 = 24 element buffer.
  filewrite([created, '/builtin/cpp/nd_dbl.cpp'], { ...
    'extern "C" int nd_dbl(const double *X, double *Y)', ...
    '{', ...
    '    for (int i = 0; i < 24; i++) { Y[i] = X[i] * 2.0; }', ...
    '    return 0;', ...
    '}' });

  B = struct();
  B.NELSON_NAME = [NAME, '_dbl'];
  B.NELSON_NAMESPACE = 'Ndbuild';
  B.MODULE_NAME = NAME;
  B.SYMBOL = 'nd_dbl';
  B.LANGUAGE = 'c';
  B.VARIABLES = struct([]);
  B.VARIABLES(1).NAME = 'X'; B.VARIABLES(1).TYPE = 'double_array'; B.VARIABLES(1).MODE = 'input';
  B.VARIABLES(1).DIMENSIONS = {2, 3, 4};
  B.VARIABLES(2).NAME = 'Y'; B.VARIABLES(2).TYPE = 'double_array'; B.VARIABLES(2).MODE = 'output';
  B.VARIABLES(2).DIMENSIONS = {2, 3, 4};
  ngen.gateway(B, created);

  try
    artifacts = ngen.build(created);
  catch ex
    if startsWith(ex.identifier, 'ngen:toolchainNotFound')
      rmdir(parent, 's');
      return % toolchain absent: skip cleanly
    end
    rethrow(ex);
  end
  assert_istrue(isfile(artifacts{1}));

  addmodule(created, NAME);
  loaded = true;

  X = reshape(1:24, [2, 3, 4]);
  Y = ndbuild_dbl(X);
  assert_isequal(size(Y), [2, 3, 4]);
  assert_isequal(Y, X * 2);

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
