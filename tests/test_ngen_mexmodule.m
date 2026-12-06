%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% <--REUSE PROCESS-->
%=============================================================================
% Tests for ngen.mexmodule - scaffold a MEX project (a C mexFunction + build
% wiring) built with Nelson's mex command. The GENERATION is compiler-free
% (asserted always); the real build+call is gated on a C compiler being
% available.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
% (1) Generation: the project tree and a working mexFunction template.
%=============================================================================
work = strrep([tempdir(), 'ngen_mm_', createGUID()], '\', '/');
try
  mkdir(work);
  r = ngen.mexmodule('myadd', work);
  assert_isequal(r.name, 'myadd');
  assert_isequal(r.project, [work, '/myadd']);
  assert_istrue(isfile(r.source));
  assert_istrue(isfile(r.buildScript));
  assert_istrue(isfile([r.project, '/README.md']));

  csrc = fileread(r.source);
  assert_istrue(contains(csrc, '#include "mex.h"'));
  assert_istrue(contains(csrc, 'void'));
  assert_istrue(contains(csrc, 'mexFunction(int nlhs, mxArray* plhs[], int nrhs, const mxArray* prhs[])'));
  assert_istrue(contains(csrc, 'mxCreateDoubleScalar'));

  bsrc = fileread(r.buildScript);
  assert_istrue(contains(bsrc, 'mex('));
  assert_istrue(contains(bsrc, 'configuremsvc'));

  rmdir(work, 's');
catch ex
  if isdir(work), try, rmdir(work, 's'); catch, end, end
  rethrow(ex);
end
%=============================================================================
% (2) DryRun writes nothing; Force overwrites.
%=============================================================================
work2 = strrep([tempdir(), 'ngen_mm2_', createGUID()], '\', '/');
try
  mkdir(work2);
  rp = ngen.mexmodule('foo', work2, 'DryRun', true);
  assert_istrue(rp.dryRun);
  assert_isfalse(isdir([work2, '/foo']));
  assert_istrue(iscell(rp.files) && ~isempty(rp.files));

  ngen.mexmodule('foo', work2);
  assert_istrue(isdir([work2, '/foo']));
  assert_istrue(startsWith(ngen_mexmodule_error_id('ngen.mexmodule(''foo'', x)', work2), 'ngen:targetAlreadyExists'));
  rF = ngen.mexmodule('foo', work2, 'Force', true);
  assert_istrue(isdir(rF.project));
  rmdir(work2, 's');
catch ex
  if isdir(work2), try, rmdir(work2, 's'); catch, end, end
  rethrow(ex);
end
%=============================================================================
% (3) Error identifiers.
%=============================================================================
work3 = strrep([tempdir(), 'ngen_mm3_', createGUID()], '\', '/');
try
  mkdir(work3);
  % Invalid name.
  assert_istrue(startsWith(ngen_mexmodule_error_id('ngen.mexmodule(''1bad'', x)', work3), 'ngen:invalidName'));
  % Non-existent Dest.
  assert_istrue(startsWith(ngen_mexmodule_error_id('ngen.mexmodule(''ok'', ''%NOPE%'')'), 'ngen:existingDirectoryExpected'));
  rmdir(work3, 's');
catch ex
  if isdir(work3), try, rmdir(work3, 's'); catch, end, end
  rethrow(ex);
end
%=============================================================================
% (4) GATED build + call: compile the trivial mex and call it.
%     Runs only when a C compiler is available.
%=============================================================================
if ispc() && ~havecompiler()
  try
    configuremsvc();
  catch
  end
end
if havecompiler()
  work4 = strrep([tempdir(), 'ngen_mm4_', createGUID()], '\', '/');
  try
    mkdir(work4);
    r = ngen.mexmodule('ngen_mex_add', work4, 'Build', true);
    assert_istrue(r.built, 'the generated mex should have built');
    assert_istrue(isfile(r.artifact));
    addpath(r.project);
    y = ngen_mex_add(2, 3);
    assert_isequal(y, 5);
    rmpath(r.project);
    % Keep work4: unloading a loaded MEX to delete it is not necessary here.
  catch ex
    try, rmpath([work4, '/ngen_mex_add']); catch, end
    rethrow(ex);
  end
else
  disp('no C compiler available; the gated MEX build+call is skipped.');
end
%=============================================================================
% Evaluate EXPR (which may reference the local x) and return the error id.
function id = ngen_mexmodule_error_id(expr, x) %#ok<INUSD>
  id = '';
  try
    eval(expr);
  catch ex
    id = ex.identifier;
  end
end
%=============================================================================
