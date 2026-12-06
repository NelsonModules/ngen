%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
if ~ismodule('ngen')
  run([fileparts(mfilename('fullpathext')), '/../loader.m']);
end
%=============================================================================
% Run the end-to-end smoke test with Build=false so it needs no toolchain: the
% toolchain examples are skipped, every other example must pass.
report = ngen.selftest('Build', false);
assert_istrue(isstruct(report));
assert_istrue(isfield(report, 'passed'));
assert_istrue(isfield(report, 'failed'));
assert_istrue(isfield(report, 'skipped'));
assert_istrue(isfield(report, 'results'));
%=============================================================================
% No example may fail.
assert_isequal(report.failed, 0);
%=============================================================================
% At least one example ran and at least one (toolchain) example was skipped.
assert_istrue(report.passed > 0);
assert_istrue(report.skipped > 0);
assert_isequal(report.passed + report.failed + report.skipped, numel(report.results));
%=============================================================================
% Every result carries the documented fields.
for k = 1:numel(report.results)
  r = report.results(k);
  assert_istrue(ischar(r.name));
  assert_istrue(islogical(r.ok));
  assert_istrue(islogical(r.skipped));
end
%=============================================================================
