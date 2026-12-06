%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% pf = ngen_clang_preflight(AUTOINSTALL)
%   Verify the whole chain the ngen.cppclass C++ backend needs, so the verb can
%   only proceed when every step is green. Unlike ngen.fromheader (which falls
%   back to the pure-.m parser), ngen.cppclass REQUIRES clang.cindex: there is no
%   .m C++ parser, so a failed preflight is a hard error for the caller. Nothing
%   here imports anything from ngen's own .m; all the C++ parsing lives in the
%   bundled ngen_cppparse.py. AUTOINSTALL (logical, default true) allows the one
%   side effect - a 'pip install libclang' into the configured interpreter (the
%   libclang wheel bundles clang.cindex AND the native library) - when the package
%   is missing.
%
%   Environment detection (python_engine + a configured pyenv) is factored into
%   ngen_python_status, and the clang.cindex probe into ngen_has_libclang, so this
%   lazy preflight and the explicit ngen.provision verb always agree.
%
%   Returns a struct PF with fields:
%     ok           true only when python_engine + a configured Python + an
%                  importable clang.cindex whose libclang native library loads
%                  are all available.
%     executable   the configured Python executable (char), or ''.
%     version      the configured Python version (char), or ''.
%     installed    true when this call ran 'pip install libclang'.
%     messages     cellstr trace of every preflight step (reported to the user).
function pf = ngen_clang_preflight(AUTOINSTALL)
  if nargin < 1 || isempty(AUTOINSTALL)
    AUTOINSTALL = true;
  end
  pf = struct('ok', false, 'executable', '', 'version', '', 'installed', false, ...
    'messages', {{}});

  % --- (1+2) python_engine present and a Python configured through pyenv. ----
  st = ngen_python_status();
  if ~st.python_engine
    pf.messages{end + 1} = 'python_engine is not available (pyenv missing); ngen.cppclass requires clang.cindex through Python.';
    return
  end
  pf.executable = st.executable;
  pf.version = st.version;
  if ~st.available
    pf.messages{end + 1} = ['no Python configured (Status=', st.status, ...
      '); run pyenv(''Version'', ''<path-to-python>=3.8'') then retry.'];
    return
  end
  pf.messages{end + 1} = ['Python ', pf.version, ' configured (', st.executable, ').'];

  % --- (3) clang.cindex importable and libclang native library loadable. ----
  if ngen_has_libclang()
    pf.messages{end + 1} = 'clang.cindex is importable and libclang loads.';
    pf.ok = true;
    return
  end

  % --- (4) install libclang on demand (a side effect on the user's Python). --
  if ~AUTOINSTALL
    pf.messages{end + 1} = 'clang.cindex is not usable and AutoInstall is false; install the ''libclang'' wheel and retry.';
    return
  end
  pf.messages{end + 1} = 'clang.cindex not usable; installing the libclang wheel (pip install libclang)...';
  cmd = ['"', st.executable, '" -m pip install libclang'];
  [status, out] = system(cmd);
  if status ~= 0
    pf.messages{end + 1} = ['pip install libclang failed (exit ', num2str(status), '): ', ...
      strtrim(ngen_first_line(out)), '.'];
    return
  end
  pf.installed = true;
  if ngen_has_libclang()
    pf.messages{end + 1} = 'libclang installed; clang.cindex is importable and libclang loads.';
    pf.ok = true;
    return
  end
  pf.messages{end + 1} = 'clang.cindex still not usable after install (libclang native library did not load).';
end
%=============================================================================
