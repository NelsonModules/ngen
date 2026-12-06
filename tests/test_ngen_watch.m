%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
workDir = strrep([tempname(), '_ngen_watch'], '\', '/');
mkdir(workDir);
try
  target = [workDir, '/header.h'];
  counter = [workDir, '/counter.txt'];
  filewrite(target, {'int add(int a, int b);'});
  filewrite(counter, {'0'});

  % (1) RunOnStart + MaxRuns=1: the action runs exactly once, no hang.
  act = @() ngen_watch_test_bump(counter);
  rep = ngen.watch(target, 'Action', act, 'MaxRuns', 1, 'RunOnStart', true, 'Interval', 0);
  assert_istrue(isstruct(rep));
  assert_isequal(rep.runs, 1);
  assert_isequal(rep.stopped, 'maxruns');
  assert_isequal(ngen_watch_test_count(counter), 1);
  assert_istrue(rep.results(1).ok);

  % (2) A change to the target between start and the first poll triggers a run.
  %     The action rewrites the target (advancing its mtime) so the loop detects
  %     the change and runs again, up to MaxRuns.
  filewrite(counter, {'0'});
  act2 = @() ngen_watch_test_touch(target, counter);
  rep2 = ngen.watch(target, 'Action', act2, 'MaxRuns', 2, 'RunOnStart', true, ...
    'Interval', 0, 'Timeout', 20);
  assert_isequal(rep2.runs, 2);
  assert_isequal(ngen_watch_test_count(counter), 2);
  assert_isequal(rep2.stopped, 'maxruns');

  % (3) 'Once' is the MaxRuns=1 shortcut.
  filewrite(counter, {'0'});
  rep3 = ngen.watch(target, 'Action', @() ngen_watch_test_bump(counter), ...
    'Once', true, 'RunOnStart', true, 'Interval', 0);
  assert_isequal(rep3.runs, 1);

  % (4) A bad Action is rejected.
  msg = '';
  try
    ngen.watch(target, 'Action', 42, 'RunOnStart', true, 'MaxRuns', 1);
  catch ex
    msg = ex.identifier;
  end
  assert_istrue(startsWith(msg, 'ngen:invalidArgument'));

  % (5) The default action re-runs ngen.fromheader on the header (toolchain-free).
  hdr = [workDir, '/lib.h'];
  filewrite(hdr, {'int mul(int a, int b);'});
  rep5 = ngen.watch(hdr, 'MaxRuns', 1, 'RunOnStart', true, 'Interval', 0);
  assert_isequal(rep5.runs, 1);
  assert_istrue(rep5.results(1).ok);

  rmdir(workDir, 's');
catch ex
  if isdir(workDir)
    rmdir(workDir, 's');
  end
  rethrow(ex);
end
%=============================================================================
function ngen_watch_test_bump(counterFile)
  n = ngen_watch_test_count(counterFile);
  filewrite(counterFile, sprintf('%d', n + 1));
end
%=============================================================================
function n = ngen_watch_test_count(counterFile)
  n = str2double(strtrim(fileread(counterFile)));
  if isnan(n)
    n = 0;
  end
end
%=============================================================================
function ngen_watch_test_touch(target, counterFile)
  ngen_watch_test_bump(counterFile);
  % Ensure the modification time visibly advances (coarse filesystem clocks).
  sleep(1.1);
  filewrite(target, {sprintf('int add(int a, int b); // %d', ngen_watch_test_count(counterFile))});
end
%=============================================================================
