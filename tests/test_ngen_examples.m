%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Run every example listed in examples/index.json and assert it completes
% without error (and, by its own logic, cleans up after itself). Reading the
% catalog keeps this test in lockstep with the examples: adding an example to
% index.json is enough to cover it here. Each example self-gates on the
% resources it actually needs - the ones tagged ["python"] fall back or skip
% when no Python environment is configured, and the ["compiler"] end-to-end
% build prints a "skipped" message and returns early when no toolchain is
% present - so running them all is safe in every environment.
%=============================================================================
if ~ismodule('ngen')
  run([fileparts(mfilename('fullpathext')), '/../loader.m']);
end
%=============================================================================
examplesDir = [fileparts(mfilename('fullpathext')), '/../examples'];
%=============================================================================
indexFile = [examplesDir, '/index.json'];
assert_istrue(isfile(indexFile));
catalog = jsondecode(fileread(indexFile));
assert_isequal(catalog.schemaVersion, 1);
examples = catalog.examples;
assert_istrue(numel(examples) > 0);
%=============================================================================
for k = 1:numel(examples)
  if iscell(examples)
    entry = examples{k};
  else
    entry = examples(k);
  end
  demoPath = [examplesDir, '/', entry.file];
  assert_istrue(isfile(demoPath));
  % Run each example in an isolated function workspace: run() executes in the
  % caller's workspace, and the examples reuse loop variables (k, ...), so
  % calling them from a helper keeps them from clobbering this test's own
  % variables.
  [failed, msg] = ngen_run_example(demoPath);
  assert_isfalse(failed, ['example ', entry.file, ' failed: ', msg]);
end
%=============================================================================
function [failed, msg] = ngen_run_example(demoPath)
  failed = false;
  msg = '';
  try
    run(demoPath);
  catch ex
    failed = true;
    msg = ex.message;
  end
end
%=============================================================================
