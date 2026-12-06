%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% report = ngen.watch(TARGET)
% report = ngen.watch(TARGET, 'Action', FCN, 'MaxRuns', N, 'Once', true, ...)
%   Watch the file TARGET (a header or any generator input) and re-run a
%   generator whenever its modification time changes. This is a LIGHT, safe
%   polling loop: it sleeps 'Interval' seconds between checks and stops on a
%   clear, bounded condition (a run budget, a wall-clock timeout, or the target
%   being removed). At the interactive prompt Ctrl-C also stops it.
%
%   Options (name-value):
%     'Action'      a function handle run on each change (and, with
%                   'RunOnStart', once at start). Default: re-run
%                   ngen.fromheader(TARGET), the simplest toolchain-free
%                   regenerator. Supply your own for ngen.wrap / ngen.gateway or
%                   any custom step.
%     'MaxRuns'     stop after this many action runs (default Inf). Use a small
%                   value to bound the loop; 'Once' is a shortcut for MaxRuns=1.
%     'Once'        (logical, default false) run exactly one action then stop.
%     'RunOnStart'  (logical, default false) run the action once immediately,
%                   before the first sleep. Makes a single regeneration testable
%                   and gives an initial build.
%     'Interval'    seconds to sleep between modification-time checks
%                   (default 1.0; 0 polls without sleeping).
%     'Timeout'     stop after this many wall-clock seconds regardless of runs
%                   (default Inf).
%     'Verbose'     (logical, default false) print a line per run.
%
%   Returns a report struct with fields:
%     .target   the watched file;
%     .runs     the number of action runs performed;
%     .stopped  why the loop ended ('maxruns', 'timeout' or 'removed');
%     .results  a struct array, one per run, with fields {ok, message, mtime}.
function report = watch(TARGET, opts)
  arguments
    TARGET {ngen_mustBeExistingFile}
    opts.Action = []
    opts.MaxRuns (1,1) {mustBeNumeric} = Inf
    opts.Once (1,1) {mustBeNumericOrLogical} = false
    opts.RunOnStart (1,1) {mustBeNumericOrLogical} = false
    opts.Interval (1,1) {mustBeNumeric} = 1.0
    opts.Timeout (1,1) {mustBeNumeric} = Inf
    opts.Verbose (1,1) {mustBeNumericOrLogical} = false
  end
  target = ngen_fwd_slash(char(TARGET));
  action = opts.Action;
  if isempty(action)
    action = @() ngen.fromheader(target);
  elseif ~isa(action, 'function_handle')
    error('ngen:invalidArgumentNgenWatchActionFunction', 'ngen.watch: ''Action'' must be a function handle.');
  end
  maxRuns = opts.MaxRuns;
  if logical(opts.Once)
    maxRuns = 1;
  end
  interval = max(0, double(opts.Interval));
  timeout = double(opts.Timeout);
  verbose = logical(opts.Verbose);

  results = struct('ok', {}, 'message', {}, 'mtime', {});
  runs = 0;
  stopped = 'maxruns';
  startTime = now();

  % Baseline modification time captured before any run, so a change the action
  % itself makes (or one that lands between start and the first poll) is seen.
  lastMtime = ngen_watch_mtime(target);

  % Optional initial run (an immediate regeneration / build).
  if logical(opts.RunOnStart) && runs < maxRuns
    [ok, msg] = ngen_watch_run(action);
    runs = runs + 1;
    results(end + 1) = struct('ok', ok, 'message', msg, 'mtime', lastMtime);
    if verbose
      ngen_watch_log(target, ok, msg);
    end
  end

  while runs < maxRuns
    if interval > 0
      sleep(interval);
    end
    if (now() - startTime) * 86400 >= timeout
      stopped = 'timeout';
      break
    end
    if ~isfile(target)
      stopped = 'removed';
      break
    end
    m = ngen_watch_mtime(target);
    if m ~= lastMtime
      lastMtime = m;
      [ok, msg] = ngen_watch_run(action);
      runs = runs + 1;
      results(end + 1) = struct('ok', ok, 'message', msg, 'mtime', m);
      if verbose
        ngen_watch_log(target, ok, msg);
      end
    end
  end

  report = struct();
  report.target = target;
  report.runs = runs;
  report.stopped = stopped;
  report.results = results;
end
%=============================================================================
function [ok, msg] = ngen_watch_run(action)
  ok = true;
  msg = '';
  try
    action();
  catch ex
    ok = false;
    msg = ex.message;
  end
end
%=============================================================================
function m = ngen_watch_mtime(path)
  m = -1;
  d = dir(path);
  if ~isempty(d) && ~d(1).isdir
    m = d(1).datenum;
  end
end
%=============================================================================
function ngen_watch_log(target, ok, msg)
  if ok
    fprintf(_('ngen.watch: [ ok ] regenerated from %s\n'), target);
  else
    fprintf(_('ngen.watch: [FAIL] %s - %s\n'), target, msg);
  end
end
%=============================================================================
