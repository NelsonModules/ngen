%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Tier-2 build test for ngen.gateway 'SmartTests', end to end:
%   scaffold a builtin module with two REAL native scalar functions
%   (int addi(int,int) and double scale(double,double)), run
%   ngen.gateway(..., 'SmartTests', true) to emit the wrappers + gateway AND a
%   rich property-based test per builtin, then
%   (1) BUILD the module with ngen.build,
%   (2) LOAD it (addmodule) and
%   (3) RUN each generated smart test in-session and assert it PASSES against the
%       real builtins. This proves the generated fuzz / invariant / determinism
%       asserts are correct and actually exercise the binding.
%
% Gated on toolchain: ngen.build raises ngen:toolchainNotFound when cmake
% or the Nelson SDK is absent; the test then skips cleanly (returns).
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
NAME = 'btsm';
parent = ngen_sm_fwd([tempdir(), 'ngen_smb_', createGUID()]);
loaded = false;
try
  mkdir(parent);
  created = ngen_sm_fwd(ngen.module(NAME, parent, 'Kind', 'builtin'));

  % Two tiny native C symbols: addi (int) and scale (double), by-reference.
  filewrite([created, '/builtin/cpp/c_addi.c'], { ...
    'int c_addi(const int *A, const int *B, int *R)', ...
    '{', ...
    '    *R = *A + *B;', ...
    '    return 0;', ...
    '}' });
  filewrite([created, '/builtin/cpp/c_scale.c'], { ...
    'int c_scale(const double *X, const double *K, double *R)', ...
    '{', ...
    '    *R = (*X) * (*K);', ...
    '    return 0;', ...
    '}' });

  % Descriptors whose SYMBOL matches the native symbols.
  Fadd = struct();
  Fadd.NELSON_NAME = [NAME, '_addi'];
  Fadd.NELSON_NAMESPACE = 'Btsm';
  Fadd.MODULE_NAME = NAME;
  Fadd.SYMBOL = 'c_addi';
  Fadd.LANGUAGE = 'c';
  Fadd.VARIABLES = struct([]);
  Fadd.VARIABLES(1).NAME = 'A'; Fadd.VARIABLES(1).TYPE = 'integer'; Fadd.VARIABLES(1).MODE = 'input';
  Fadd.VARIABLES(2).NAME = 'B'; Fadd.VARIABLES(2).TYPE = 'integer'; Fadd.VARIABLES(2).MODE = 'input';
  Fadd.VARIABLES(3).NAME = 'R'; Fadd.VARIABLES(3).TYPE = 'integer'; Fadd.VARIABLES(3).MODE = 'output';

  Fscale = struct();
  Fscale.NELSON_NAME = [NAME, '_scale'];
  Fscale.NELSON_NAMESPACE = 'Btsm';
  Fscale.MODULE_NAME = NAME;
  Fscale.SYMBOL = 'c_scale';
  Fscale.LANGUAGE = 'c';
  Fscale.VARIABLES = struct([]);
  Fscale.VARIABLES(1).NAME = 'X'; Fscale.VARIABLES(1).TYPE = 'double'; Fscale.VARIABLES(1).MODE = 'input';
  Fscale.VARIABLES(2).NAME = 'K'; Fscale.VARIABLES(2).TYPE = 'double'; Fscale.VARIABLES(2).MODE = 'input';
  Fscale.VARIABLES(3).NAME = 'R'; Fscale.VARIABLES(3).TYPE = 'double'; Fscale.VARIABLES(3).MODE = 'output';

  ngen.gateway([Fadd, Fscale], created, 'SmartTests', true);

  addiTest = [created, '/tests/test_', NAME, '_addi.m'];
  scaleTest = [created, '/tests/test_', NAME, '_scale.m'];
  assert_istrue(isfile(addiTest));
  assert_istrue(isfile(scaleTest));
  % Sanity: the smart tests carry the fuzz battery and the determinism check.
  assert_istrue(contains(fileread(addiTest), 'ngen_smart_cartesian'));
  assert_istrue(contains(fileread(scaleTest), 'isequaln'));

  % (1) Build the generated module.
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
  gatewayLib = ngen_sm_fwd(artifacts{1});
  assert_istrue(isfile(gatewayLib));

  % (2) Load the freshly built module: the builtins are now callable.
  addmodule(created, NAME);
  loaded = true;

  % Baseline: the native computations are wired correctly.
  assert_isequal(double(btsm_addi(int32(2), int32(3))), 5);
  assert_isequal(class(btsm_addi(int32(2), int32(3))), 'int32');
  assert_isequal(btsm_scale(1.5, 4.0), 6.0);

  % (3) RUN the generated smart tests against the real builtins. Any failed
  % assert inside them throws and fails this test.
  [failed, msg] = ngen_sm_run_test(addiTest);
  assert_isfalse(failed, ['generated smart test for btsm_addi failed: ', msg]);
  [failed, msg] = ngen_sm_run_test(scaleTest);
  assert_isfalse(failed, ['generated smart test for btsm_scale failed: ', msg]);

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
function [failed, msg] = ngen_sm_run_test(testPath)
  failed = false;
  msg = '';
  try
    run(testPath);
  catch e
    failed = true;
    msg = e.message;
  end
end
%=============================================================================
function p = ngen_sm_fwd(p)
  p = strrep(p, '\', '/');
end
%=============================================================================
