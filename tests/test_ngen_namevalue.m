%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen name-value options. In the GATEWAY a VARIABLE flagged NAMEVALUE becomes a
% trailing 'Name', value option normalized at the top of the builtin (match
% names, apply defaults, type-check, run an optional validator) before the fixed
% positional inputs. In ngen.addmacro the 'Arguments' spec accepts NAMEVALUE
% entries emitted as an 'opts.NAME' arguments-block row and a trailing 'opts'
% parameter. A tier-2 gated build drives a real name-value builtin from Nelson.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
addpath([fileparts(mfilename('fullpathext')), '/helpers']);
%=============================================================================
% (1) GATEWAY name-value normalization + defaults + validator codegen.
work = ngen_nvfwd([tempdir(), 'ngen_nv_', createGUID()]);
mkdir(work);
try
  F = struct();
  F.NELSON_NAME = 'scaleopt'; F.NELSON_NAMESPACE = 'Nv'; F.MODULE_NAME = 'nv';
  F.SYMBOL = 'c_scaleopt'; F.LANGUAGE = 'c'; F.CALLING = 'byval';
  F.VARIABLES = struct([]);
  F.VARIABLES(1).NAME = 'x';      F.VARIABLES(1).TYPE = 'double';  F.VARIABLES(1).MODE = 'input';
  F.VARIABLES(1).NAMEVALUE = false; F.VARIABLES(1).DEFAULT = [];    F.VARIABLES(1).VALIDATOR = [];
  F.VARIABLES(2).NAME = 'tol';    F.VARIABLES(2).TYPE = 'double';  F.VARIABLES(2).MODE = 'input';
  F.VARIABLES(2).NAMEVALUE = true;  F.VARIABLES(2).DEFAULT = '0.5'; F.VARIABLES(2).VALIDATOR = '$ >= 0.0';
  F.VARIABLES(3).NAME = 'iters';  F.VARIABLES(3).TYPE = 'integer'; F.VARIABLES(3).MODE = 'input';
  F.VARIABLES(3).NAMEVALUE = true;  F.VARIABLES(3).DEFAULT = '3';   F.VARIABLES(3).VALIDATOR = [];
  F.VARIABLES(4).NAME = 'result'; F.VARIABLES(4).TYPE = 'double';  F.VARIABLES(4).MODE = 'output';
  F.VARIABLES(4).NAMEVALUE = false; F.VARIABLES(4).DEFAULT = [];    F.VARIABLES(4).VALIDATOR = [];
  ngen.gateway(F, work);
  cpp = fileread([work, '/scaleoptBuiltin.cpp']);
  gw = fileread([work, '/Gateway.cpp']);

  % nargin bounded range: 1 fixed input, up to 1 + 2*2 = 5 (two options).
  assert_istrue(contains(cpp, 'nargincheck(argIn, 1, 5);'));
  % Option defaults declared with the native scratch value.
  assert_istrue(contains(cpp, 'double tol_value = 0.5;'));
  assert_istrue(contains(cpp, 'int iters_value = 3;'));
  % Pair walk from the fixed offset, name match, scalar check, type promotion.
  assert_istrue(contains(cpp, '// NAME-VALUE OPTIONS'));
  assert_istrue(contains(cpp, 'for (indexType nv_k = (indexType)1; nv_k + 1 < (indexType)argIn.size(); nv_k += 2)'));
  assert_istrue(contains(cpp, 'std::string nv_name = argIn[nv_k].asUtf8String();'));
  assert_istrue(contains(cpp, 'if (nv_name == "tol")'));
  assert_istrue(contains(cpp, 'else if (nv_name == "iters")'));
  assert_istrue(contains(cpp, 'nv_val.promoteType(NLS_DOUBLE);'));
  assert_istrue(contains(cpp, 'tol_value = *((double*)nv_val.dataPointer());'));
  % Optional validator on tol.
  assert_istrue(contains(cpp, 'if (!(tol_value >= 0.0))'));
  % Unknown option rejected; odd count rejected.
  assert_istrue(contains(cpp, 'Unknown name-value option: %s.'));
  assert_istrue(contains(cpp, '% 2 != 0'));
  % Options expose the same scalar-input handles, forwarded by value.
  assert_istrue(contains(cpp, 'double* tol_ptr = &tol_value;'));
  assert_istrue(contains(cpp, 'int* iters_ptr = &iters_value;'));
  assert_istrue(contains(cpp, 'c_scaleopt ( *x_ptr, *tol_ptr, *iters_ptr);'));
  assert_istrue(contains(cpp, 'extern double c_scaleopt ( double X, double TOL, int ITERS);'));
  % The gateway table marks nargin variable (-1), nargout fixed (1).
  assert_istrue(contains(gw, ', 1, -1, CPP_BUILTIN }'));
  rmdir(work, 's');
catch ex
  if isdir(work), rmdir(work, 's'); end
  rethrow(ex);
end
%=============================================================================
% (2) A function with NO name-value option is UNCHANGED (byte-identical guard).
work = ngen_nvfwd([tempdir(), 'ngen_nonv_', createGUID()]);
mkdir(work);
try
  P = struct();
  P.NELSON_NAME = 'padd'; P.NELSON_NAMESPACE = 'Nv'; P.MODULE_NAME = 'nv';
  P.SYMBOL = 'c_padd'; P.LANGUAGE = 'c'; P.CALLING = 'byval';
  P.VARIABLES = struct([]);
  P.VARIABLES(1).NAME = 'A'; P.VARIABLES(1).TYPE = 'double'; P.VARIABLES(1).MODE = 'input';
  P.VARIABLES(2).NAME = 'B'; P.VARIABLES(2).TYPE = 'double'; P.VARIABLES(2).MODE = 'input';
  P.VARIABLES(3).NAME = 'R'; P.VARIABLES(3).TYPE = 'double'; P.VARIABLES(3).MODE = 'output';
  ngen.gateway(P, work);
  cpp = fileread([work, '/paddBuiltin.cpp']);
  assert_istrue(contains(cpp, 'nargincheck(argIn, 2, 2);'));
  assert_isfalse(contains(cpp, 'NAME-VALUE'));
  assert_isfalse(contains(cpp, 'nv_name'));
  rmdir(work, 's');
catch ex
  if isdir(work), rmdir(work, 's'); end
  rethrow(ex);
end
%=============================================================================
% (3) An invalid name-value layout is rejected (a fixed input after an option).
work = ngen_nvfwd([tempdir(), 'ngen_nvbad_', createGUID()]);
mkdir(work);
try
  B = struct();
  B.NELSON_NAME = 'nvbad'; B.NELSON_NAMESPACE = 'Nv'; B.MODULE_NAME = 'nv';
  B.SYMBOL = 'c_nvbad'; B.LANGUAGE = 'c'; B.CALLING = 'byval';
  B.VARIABLES = struct([]);
  B.VARIABLES(1).NAME = 'opt';  B.VARIABLES(1).TYPE = 'double'; B.VARIABLES(1).MODE = 'input'; B.VARIABLES(1).NAMEVALUE = true; B.VARIABLES(1).DEFAULT = '0';
  B.VARIABLES(2).NAME = 'tail'; B.VARIABLES(2).TYPE = 'double'; B.VARIABLES(2).MODE = 'input'; B.VARIABLES(2).NAMEVALUE = false; B.VARIABLES(2).DEFAULT = [];
  failed = false;
  try
    ngen.gateway(B, work);
  catch
    failed = true;
  end
  assert_istrue(failed);
  rmdir(work, 's');
catch ex
  if isdir(work), rmdir(work, 's'); end
  rethrow(ex);
end
%=============================================================================
% (4) ngen.addmacro 'Arguments' with a NAME-VALUE entry -> opts.NAME + 'opts'
% parameter, a runnable stub that applies a default and enforces a validator.
NAME = 'nvargmod';
destParent = ngen_nvfwd([tempdir(), 'ngen_nvarg_', createGUID()]);
loaded = false;
try
  mkdir(destParent);
  created = ngen.module(NAME, destParent, 'Kind', 'macro');
  A = struct('NAME', {}, 'SIZE', {}, 'TYPE', {}, 'VALIDATORS', {}, 'DEFAULT', {}, 'NAMEVALUE', {});
  A(1) = struct('NAME', 'x',   'SIZE', [1 1], 'TYPE', 'double', 'VALIDATORS', {{}},               'DEFAULT', [],       'NAMEVALUE', false);
  A(2) = struct('NAME', 'tol', 'SIZE', [1 1], 'TYPE', 'double', 'VALIDATORS', {{'mustBePositive'}}, 'DEFAULT', '1e-3', 'NAMEVALUE', true);
  typed = ngen.addmacro(created, 'nvfun', 'Arguments', A);
  tsrc = fileread(typed);
  assert_istrue(contains(tsrc, 'function varargout = nvfun(x, opts)'));
  assert_istrue(contains(tsrc, 'x (1,1) double'));
  assert_istrue(contains(tsrc, 'opts.tol (1,1) double {mustBePositive} = 1e-3'));

  run([created, '/loader.m']);
  loaded = true;
  run([created, '/etc/startup.m']);
  assert_istrue(isempty(nvfun(2)));               % default tol applied, runs
  assert_istrue(isempty(nvfun(2, 'tol', 5)));     % explicit option, runs
  bad = false;
  try
    nvfun(2, 'tol', -1);                          % fails mustBePositive
  catch
    bad = true;
  end
  assert_istrue(bad);
  run([created, '/etc/finish.m']);
  removemodule(NAME);
  loaded = false;

  % A positional entry after a name-value one is rejected.
  Abad = struct('NAME', {}, 'NAMEVALUE', {});
  Abad(1) = struct('NAME', 'a', 'NAMEVALUE', true);
  Abad(2) = struct('NAME', 'b', 'NAMEVALUE', false);
  ngen_assert_error_id('ngen.addmacro(created, ''badnv'', ''Arguments'', Abad)', ...
    'ngen:invalidArgumentsPositionalArgumentsEntryCannot');

  rmdir(destParent, 's');
catch ex
  if loaded && ismodule(NAME)
    removemodule(NAME);
  end
  if isdir(destParent)
    rmdir(destParent, 's');
  end
  rethrow(ex);
end
%=============================================================================
% (5) TIER-2 GATED BUILD: a real name-value builtin driven from Nelson. Skips
% cleanly with no toolchain (ngen.build raises ngen:toolchainNotFound).
NAME = 'nvbuild';
parent = ngen_nvfwd([tempdir(), 'ngen_nvbuild_', createGUID()]);
loaded = false;
try
  mkdir(parent);
  created = ngen_nvfwd(ngen.module(NAME, parent, 'Kind', 'builtin'));

  % Native symbol: x * iters + tol.
  filewrite([created, '/builtin/cpp/c_scaleopt.c'], { ...
    'double c_scaleopt(double x, double tol, int iters)', ...
    '{', ...
    '    return x * (double)iters + tol;', ...
    '}' });

  F = struct();
  F.NELSON_NAME = [NAME, '_scaleopt']; F.NELSON_NAMESPACE = 'Nvbuild'; F.MODULE_NAME = NAME;
  F.SYMBOL = 'c_scaleopt'; F.LANGUAGE = 'c'; F.CALLING = 'byval';
  F.VARIABLES = struct([]);
  F.VARIABLES(1).NAME = 'x';      F.VARIABLES(1).TYPE = 'double';  F.VARIABLES(1).MODE = 'input';
  F.VARIABLES(1).NAMEVALUE = false; F.VARIABLES(1).DEFAULT = [];    F.VARIABLES(1).VALIDATOR = [];
  F.VARIABLES(2).NAME = 'tol';    F.VARIABLES(2).TYPE = 'double';  F.VARIABLES(2).MODE = 'input';
  F.VARIABLES(2).NAMEVALUE = true;  F.VARIABLES(2).DEFAULT = '0.5'; F.VARIABLES(2).VALIDATOR = '$ >= 0.0';
  F.VARIABLES(3).NAME = 'iters';  F.VARIABLES(3).TYPE = 'integer'; F.VARIABLES(3).MODE = 'input';
  F.VARIABLES(3).NAMEVALUE = true;  F.VARIABLES(3).DEFAULT = '3';   F.VARIABLES(3).VALIDATOR = [];
  F.VARIABLES(4).NAME = 'result'; F.VARIABLES(4).TYPE = 'double';  F.VARIABLES(4).MODE = 'output';
  F.VARIABLES(4).NAMEVALUE = false; F.VARIABLES(4).DEFAULT = [];    F.VARIABLES(4).VALIDATOR = [];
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
  assert_istrue(isfile(ngen_nvfwd(artifacts{1})));

  addmodule(created, NAME);
  loaded = true;
  % Defaults: tol = 0.5, iters = 3 -> 2*3 + 0.5 = 6.5.
  assert_isequal(double(nvbuild_scaleopt(2)), 6.5);
  % One option overridden: iters = 4 -> 2*4 + 0.5 = 8.5.
  assert_isequal(double(nvbuild_scaleopt(2, 'iters', int32(4))), 8.5);
  % Both options, order-independent: tol = 1.0, iters = 4 -> 2*4 + 1 = 9.
  assert_isequal(double(nvbuild_scaleopt(2, 'iters', int32(4), 'tol', 1.0)), 9);
  assert_isequal(double(nvbuild_scaleopt(2, 'tol', 1.0, 'iters', int32(4))), 9);
  % Validator: a negative tol is rejected.
  bad = false;
  try
    nvbuild_scaleopt(2, 'tol', -1.0);
  catch
    bad = true;
  end
  assert_istrue(bad);
  % Unknown option is rejected.
  bad = false;
  try
    nvbuild_scaleopt(2, 'nope', 1.0);
  catch
    bad = true;
  end
  assert_istrue(bad);
  % Odd trailing count is rejected.
  bad = false;
  try
    nvbuild_scaleopt(2, 'tol');
  catch
    bad = true;
  end
  assert_istrue(bad);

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
function p = ngen_nvfwd(p)
  p = strrep(p, '\', '/');
end
%=============================================================================
