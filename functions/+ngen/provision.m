%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% report = ngen.provision()
% report = ngen.provision('check')
% report = ngen.provision(..., 'CppSupport', true)
% report = ngen.provision(..., 'AutoInstall', false)
%
%   Check and, on demand, install ngen's OPTIONAL Python dependencies so the
%   Python-backed verbs are ready before their first use - an explicit,
%   offline/CI-friendly alternative to the lazy auto-install that
%   ngen.fromheader('Backend', 'python') and ngen.cppclass perform on first call.
%
%   ngen itself stays pure-.m; these packages live in the user's pyenv()-
%   configured Python, NOT bundled with ngen, and 'nmm install' of ngen pulls
%   none of them (by design). Provisioning is what puts them there up front.
%
%   Packages:
%     pycparser  the C full-fidelity backend (ngen.fromheader Backend='python').
%     libclang   the C++ backend (clang.cindex, used by ngen.cppclass) - only
%                when 'CppSupport' is true.
%
%   Actions:
%     'ensure' (default)  ensure the requested packages are importable, installing
%                         a missing one when 'AutoInstall' is true.
%     'check'             DIAGNOSE ONLY - report presence/absence, install nothing.
%
%   Options:
%     'CppSupport'  (logical, default false)  also ensure libclang for the C++ path.
%     'AutoInstall' (logical, default true)   allow installing a missing package;
%                   when false, 'ensure' behaves like 'check' and additionally
%                   reports what it WOULD install.
%
%   ngen.provision NEVER auto-configures pyenv (that is the user's environment
%   choice): a missing python_engine or an unconfigured pyenv is reported in the
%   struct with guidance, not raised as an error. Only genuinely invalid usage
%   (an unknown action) raises a ngen:* error.
%
%   Returns a struct REPORT with fields:
%     .ok         logical, true when the requested backend(s) are ready.
%     .action     the resolved action ('ensure' or 'check').
%     .python     struct: available (logical), executable (char), version (char).
%     .pycparser  'present' | 'installed' | 'failed' | 'missing'.
%     .libclang   'present' | 'installed' | 'failed' | 'skipped' | 'missing'.
%     .messages   cellstr trace of every step.
function report = provision(varargin)
  % --- Split an OPTIONAL leading action token from the name-value options. ----
  % A leading positional and trailing name-value pairs cannot share one arguments
  % block, so the bare action ('check') is peeled off here and the rest parsed by
  % the private options validator. A first argument that is itself an option name
  % ('CppSupport'/'AutoInstall') is NOT an action - the default action stands.
  action = 'ensure';
  args = varargin;
  if ~isempty(args) && (ischar(args{1}) || (isstring(args{1}) && isscalar(args{1})))
    if ~ngen_is_provision_option(args{1})
      action = lower(char(args{1}));
      args = args(2:end);
    end
  end
  ngen_mustBeProvisionAction(action);
  opts = ngen_provision_options(args{:});
  cppSupport = logical(opts.CppSupport);
  autoInstall = logical(opts.AutoInstall);
  % 'check' never installs; 'ensure' with AutoInstall false is diagnose-only too.
  diagnoseOnly = strcmp(action, 'check') || ~autoInstall;

  report = struct();
  report.ok = false;
  report.action = action;
  report.python = struct('available', false, 'executable', '', 'version', '');
  report.pycparser = 'missing';
  report.libclang = 'skipped';
  report.messages = {};

  % --- Environment gate (no side effect, no auto-configuration). --------------
  st = ngen_python_status();
  report.python.available = st.available;
  report.python.executable = st.executable;
  report.python.version = st.version;
  if ~st.python_engine
    report.pycparser = 'missing';
    report.libclang = 'missing';
    report.messages{end + 1} = ['python_engine is not available (pyenv missing); ', ...
      'ngen''s Python backends cannot be provisioned. Use the pure-.m backend ', ...
      '(ngen.fromheader ''Backend'', ''m''), which needs no Python.'];
    return
  end
  if ~st.available
    report.pycparser = 'missing';
    report.libclang = 'missing';
    report.messages{end + 1} = ['no Python is configured (Status=', st.status, '); run ', ...
      'pyenv(''Version'', ''<path-to-python>'') with Python >= 3.10, then retry. ', ...
      'ngen does not auto-configure pyenv (your environment choice).'];
    return
  end
  report.messages{end + 1} = ['Python ', st.version, ' configured (', st.executable, ').'];

  % --- pycparser: the C full-fidelity backend (always part of 'ensure'). ------
  if ngen_has_pycparser()
    report.pycparser = 'present';
    report.messages{end + 1} = 'pycparser is importable (C full-fidelity backend ready).';
  elseif diagnoseOnly
    report.pycparser = 'missing';
    if ~autoInstall && strcmp(action, 'ensure')
      report.messages{end + 1} = 'pycparser is not installed; would install it (pip install pycparser) [AutoInstall is false].';
    else
      report.messages{end + 1} = 'pycparser is not installed (C full-fidelity backend unavailable).';
    end
  else
    report.messages{end + 1} = 'pycparser not found; installing it (pip install pycparser)...';
    [report.pycparser, msg] = ngen_pip_install(st.executable, 'pycparser', @ngen_has_pycparser);
    report.messages{end + 1} = msg;
  end

  % --- libclang: the C++ backend (clang.cindex), only when requested. ---------
  if cppSupport
    if ngen_has_libclang()
      report.libclang = 'present';
      report.messages{end + 1} = 'clang.cindex is importable and libclang loads (C++ backend ready).';
    elseif diagnoseOnly
      report.libclang = 'missing';
      if ~autoInstall && strcmp(action, 'ensure')
        report.messages{end + 1} = 'clang.cindex is not usable; would install the libclang wheel (pip install libclang) [AutoInstall is false].';
      else
        report.messages{end + 1} = 'clang.cindex is not usable (C++ backend unavailable).';
      end
    else
      report.messages{end + 1} = 'clang.cindex not usable; installing the libclang wheel (pip install libclang)...';
      [report.libclang, msg] = ngen_pip_install(st.executable, 'libclang', @ngen_has_libclang);
      report.messages{end + 1} = msg;
    end
  elseif strcmp(action, 'check')
    % 'check' always reports libclang presence, even without CppSupport.
    if ngen_has_libclang()
      report.libclang = 'present';
      report.messages{end + 1} = 'clang.cindex is importable and libclang loads (C++ backend ready).';
    else
      report.libclang = 'missing';
      report.messages{end + 1} = 'clang.cindex is not usable (C++ backend unavailable; pass ''CppSupport'', true to provision it).';
    end
  else
    report.libclang = 'skipped';
    report.messages{end + 1} = 'C++ support not requested (''CppSupport'' is false); libclang not provisioned.';
  end

  % --- Overall readiness of the requested backend(s). -------------------------
  pyReady = any(strcmp(report.pycparser, {'present', 'installed'}));
  cppReady = ~cppSupport || any(strcmp(report.libclang, {'present', 'installed'}));
  report.ok = report.python.available && pyReady && cppReady;
end
%=============================================================================
