%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Tests for ngen.fmu - a THIN, validated delegation to Nelson's native FMU
% import (module nflow_fmi: fmiInfo / fmuToBlock). ngen does not parse or
% simulate FMI. The validation and DryRun run without touching the FMU runtime;
% the real end-to-end delegation is gated on nflow_fmi being loaded and a real
% .fmu fixture existing in the Nelson tree.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
% (1) Validation and DryRun (no FMU runtime touched).
%=============================================================================
work = strrep([tempdir(), 'ngen_fmu_', createGUID()], '\', '/');
try
  mkdir(work);
  fakeFmu = [work, '/model.fmu'];
  filewrite(fakeFmu, {''});   % a path with the right shape (never opened on DryRun)

  r = ngen.fmu(fakeFmu, 'DryRun', true);
  assert_istrue(r.dryRun);
  assert_istrue(isempty(r.info));       % no fmiInfo on DryRun
  assert_istrue(isempty(r.block));      % no fmuToBlock on DryRun
  assert_isfalse(r.valid);
  assert_isequal(r.target, fakeFmu);
  assert_istrue(iscell(r.summary) && ~isempty(r.summary));
  assert_istrue(~isempty(r.tryIt));

  rmdir(work, 's');
catch ex
  if isdir(work), try, rmdir(work, 's'); catch, end, end
  rethrow(ex);
end
%=============================================================================
% (2) Error identifiers for bad input.
%=============================================================================
work2 = strrep([tempdir(), 'ngen_fmu2_', createGUID()], '\', '/');
try
  mkdir(work2);
  % Empty target.
  assert_istrue(startsWith(ngen_fmu_error_id('ngen.fmu('''')'), 'ngen:invalidTarget'));
  % A file that is not a .fmu and not a directory -> unsupportedTarget
  % (shape check runs before any delegation).
  bad = [work2, '/thing.txt'];
  filewrite(bad, {'not an fmu'});
  assert_istrue(startsWith(ngen_fmu_error_id('ngen.fmu(x)', bad), 'ngen:unsupportedTarget'));
  % A non-existent .fmu path: existence is checked cleanly when nflow_fmi is
  % loaded; when it is not, the moduleRequired gate fires first. Accept either.
  missing = [work2, '/nope.fmu'];
  idMissing = ngen_fmu_error_id('ngen.fmu(x)', missing);
  assert_istrue(any(cellfun(@(c) startsWith(idMissing, c), {'ngen:existingFileExpected', 'ngen:moduleRequired'})), ...
    ['unexpected id for a missing .fmu: ', idMissing]);
  rmdir(work2, 's');
catch ex
  if isdir(work2), try, rmdir(work2, 's'); catch, end, end
  rethrow(ex);
end
%=============================================================================
% (3) GATED end-to-end delegation: a real FMU fixture -> fmiInfo + an fmu block.
%     Runs only when nflow_fmi is loaded and a fixture exists in the Nelson tree.
%=============================================================================
fixture = [nelsonroot(), '/modules/nflow_fmi/examples/BouncingBall.fmu'];
if ismodule('nflow_fmi') && isfile(fixture)
  r = ngen.fmu(fixture);
  assert_isfalse(r.dryRun);
  assert_istrue(isstruct(r.info));
  assert_istrue(isfield(r.info, 'fmiVersion'));
  assert_istrue(r.valid);
  assert_isequal(r.block.type, 'fmu');
  assert_istrue(isfield(r.block, 'outputs'));

  % 'ToBlock', false only inspects (no block formed).
  rInfo = ngen.fmu(fixture, 'ToBlock', false);
  assert_istrue(isstruct(rInfo.info));
  assert_istrue(isempty(rInfo.block));
  assert_isfalse(rInfo.valid);

  % 'LibraryFile' writes a one-block library.json and echoes it.
  workLib = strrep([tempdir(), 'ngen_fmu_lib_', createGUID()], '\', '/');
  try
    mkdir(workLib);
    libFile = [workLib, '/library.json'];
    rLib = ngen.fmu(fixture, 'LibraryFile', libFile);
    assert_istrue(isfile(libFile));
    assert_isequal(rLib.library, libFile);
    rmdir(workLib, 's');
  catch ex
    if isdir(workLib), try, rmdir(workLib, 's'); catch, end, end
    rethrow(ex);
  end
else
  disp('nflow_fmi not loaded or no FMU fixture found; the end-to-end delegation is skipped.');
end
%=============================================================================
% Evaluate EXPR (which may reference the local x) and return the error id.
function id = ngen_fmu_error_id(expr, x) %#ok<INUSD>
  id = '';
  try
    eval(expr);
  catch ex
    id = ex.identifier;
  end
end
%=============================================================================
