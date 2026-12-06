%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% report = ngen.selftest()
% report = ngen.selftest('Build', false, 'Verbose', true, 'KeepArtifacts', false)
%   Run ngen's own embedded examples end to end as a smoke test and return a
%   pass/fail report. The examples are discovered from examples/index.json (the
%   same catalog tests/test_ngen_examples.m consumes) and each is executed in an
%   isolated function workspace, exactly like that test, so this verb never
%   duplicates the module's real generators - it drives them.
%
%   Options (name-value):
%     'Build'         (logical, default true)  when false, the examples that
%                     require a C/C++ toolchain (tagged "compiler" in the
%                     catalog) are skipped, so the smoke test runs on a machine
%                     with no compiler. The toolchain examples self-gate anyway
%                     (they print "skipped" and return early when no toolchain is
%                     present), so 'Build' true is safe everywhere too.
%     'Verbose'       (logical, default false)  print a line per example as it
%                     runs; otherwise only the final summary is printed.
%     'KeepArtifacts' (logical, default false)  keep the throwaway working
%                     directory the run uses; otherwise it is created under
%                     tempname() and removed at the end. The examples write their
%                     own temporary trees under tempdir(); nothing is ever
%                     written into the ngen repository tree.
%
%   The report is a struct with fields:
%     .passed   number of examples that ran and completed without error;
%     .failed   number of examples that ran and raised an error;
%     .skipped  number of examples not run (toolchain examples with Build=false);
%     .seconds  total wall-clock time of the run;
%     .results  a struct array, one entry per example, with fields
%               {name, ok, skipped, message, seconds}.
%
%   When no output is requested, ngen.selftest prints the summary and ERRORS if
%   any example failed, so `ngen.selftest()` at the prompt is a real gate. When
%   an output is requested it returns the report and never errors.
function varargout = selftest(opts)
  arguments
    opts.Build (1,1) {mustBeNumericOrLogical} = true
    opts.Verbose (1,1) {mustBeNumericOrLogical} = false
    opts.KeepArtifacts (1,1) {mustBeNumericOrLogical} = false
  end
  doBuild = logical(opts.Build);
  verbose = logical(opts.Verbose);
  keep = logical(opts.KeepArtifacts);

  examplesDir = ngen_fwd_slash([ngen_module_root(), '/examples']);
  indexFile = [examplesDir, '/index.json'];
  if ~isfile(indexFile)
    error('ngen:existingFileExpectedExamplesIndexJsonNot', 'examples/index.json not found.');
  end
  catalog = jsondecode(fileread(indexFile));
  examples = catalog.examples;

  results = struct('name', {}, 'ok', {}, 'skipped', {}, 'message', {}, 'seconds', {});
  passed = 0;
  failed = 0;
  skipped = 0;

  % Run inside a fresh throwaway working directory so any stray relative write
  % lands there (never in the repo tree). The examples still create their own
  % temporary trees under tempdir() and clean up after themselves.
  workDir = ngen_fwd_slash([tempname(), '_ngen_selftest']);
  mkdir(workDir);
  previousDir = ngen_fwd_slash(pwd());
  cd(workDir);

  % Time with now() (wall clock in serial days): robust and independent of the
  % global tic/toc, which the examples themselves may use.
  totalStart = now();
  for k = 1:numel(examples)
    if iscell(examples)
      entry = examples{k};
    else
      entry = examples(k);
    end
    name = entry.file;
    demoPath = [examplesDir, '/', name];
    needsCompiler = ngen_entry_requires(entry, 'compiler');
    if ~doBuild && needsCompiler
      skipped = skipped + 1;
      results(end + 1) = ngen_result(name, true, true, 'skipped (Build=false, requires a toolchain)', 0);
      if verbose
        fprintf(_('ngen.selftest: [skip] %s (requires a toolchain)\n'), name);
      end
      continue;
    end
    exStart = now();
    [ok, msg] = ngen_selftest_run_one(demoPath);
    seconds = (now() - exStart) * 86400;
    if ok
      passed = passed + 1;
    else
      failed = failed + 1;
    end
    results(end + 1) = ngen_result(name, ok, false, msg, seconds);
    if verbose
      if ok
        fprintf(_('ngen.selftest: [ ok ] %s (%.2f s)\n'), name, seconds);
      else
        fprintf(_('ngen.selftest: [FAIL] %s - %s\n'), name, msg);
      end
    end
  end
  totalSeconds = (now() - totalStart) * 86400;

  cd(previousDir);
  if ~keep && isdir(workDir)
    rmdir(workDir, 's');
  end

  report = struct();
  report.passed = passed;
  report.failed = failed;
  report.skipped = skipped;
  report.seconds = totalSeconds;
  report.results = results;

  fprintf(_('ngen.selftest: %d passed, %d failed, %d skipped (%.2f s).\n'), ...
    passed, failed, skipped, totalSeconds);

  if nargout > 0
    varargout{1} = report;
    return
  end
  % No output requested: print a compact per-example PASS/FAIL table (unless the
  % rows were already streamed by 'Verbose'), then be a real gate.
  if ~verbose
    ngen_selftest_print(results);
  end
  if failed > 0
    names = {};
    for k = 1:numel(results)
      if ~results(k).ok && ~results(k).skipped
        names{end + 1} = results(k).name;
      end
    end
    error('ngen:selftestFailed', '%s%s.', sprintf(_('ngen.selftest: %d example(s) failed: '), failed), strjoin(names, ', '));
  end
end
%=============================================================================
function r = ngen_result(name, ok, skipped, message, seconds)
  r = struct('name', name, 'ok', logical(ok), 'skipped', logical(skipped), ...
    'message', message, 'seconds', seconds);
end
%=============================================================================
function ngen_selftest_print(results)
  for k = 1:numel(results)
    r = results(k);
    if r.skipped
      fprintf(_('  [skip] %s\n'), r.name);
    elseif r.ok
      fprintf(_('  [ ok ] %s (%.2f s)\n'), r.name, r.seconds);
    else
      fprintf(_('  [FAIL] %s - %s\n'), r.name, r.message);
    end
  end
end
%=============================================================================
function tf = ngen_entry_requires(entry, tag)
  tf = false;
  if ~isfield(entry, 'requirements')
    return
  end
  req = entry.requirements;
  if isempty(req)
    return
  end
  if ischar(req)
    req = {req};
  end
  for k = 1:numel(req)
    if iscell(req)
      value = req{k};
    else
      value = req(k);
    end
    if strcmp(char(value), tag)
      tf = true;
      return
    end
  end
end
%=============================================================================
% Run one example in an isolated function workspace: run() executes in the
% caller's workspace and the examples reuse loop variables, so calling them from
% a helper keeps them from clobbering the caller's own variables.
function [ok, msg] = ngen_selftest_run_one(demoPath)
  ok = true;
  msg = '';
  try
    run(demoPath);
  catch ex
    ok = false;
    msg = ex.message;
  end
end
%=============================================================================
