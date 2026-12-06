%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% pf = ngen_python_preflight(AUTOINSTALL)
%   Verify the whole chain the ngen.fromheader python backend needs, so the
%   backend can only be used when every step is green (otherwise the caller falls
%   back to the pure-.m parser with a reported message). Nothing here imports
%   anything from ngen's own .m; all the Python parsing lives in the bundled
%   ngen_pycparse.py. AUTOINSTALL (logical, default true) allows the one side
%   effect - a 'pip install pycparser' into the configured interpreter - when the
%   package is missing.
%
%   Environment detection (python_engine + a configured pyenv) is factored into
%   ngen_python_status, and the pycparser probe into ngen_has_pycparser, so this
%   lazy preflight and the explicit ngen.provision verb always agree.
%
%   Returns a struct PF with fields:
%     ok           true only when python_engine + a configured Python + an
%                  importable pycparser are all available.
%     executable   the configured Python executable (char), or ''.
%     version      the configured Python version (char), or ''.
%     installed    true when this call ran 'pip install pycparser'.
%     messages     cellstr trace of every preflight step (reported to the user).
function pf = ngen_python_preflight(AUTOINSTALL)
  if nargin < 1 || isempty(AUTOINSTALL)
    AUTOINSTALL = true;
  end
  pf = struct('ok', false, 'executable', '', 'version', '', 'installed', false, ...
    'messages', {{}});

  % --- (1+2) python_engine present and a Python configured through pyenv. ----
  st = ngen_python_status();
  if ~st.python_engine
    pf.messages{end + 1} = 'python_engine is not available (pyenv missing); using the .m parser.';
    return
  end
  pf.executable = st.executable;
  pf.version = st.version;
  if ~st.available
    pf.messages{end + 1} = ['no Python configured (Status=', st.status, ...
      '); run pyenv(''Version'', ''<path-to-python>=3.10'') then retry; using the .m parser.'];
    return
  end
  pf.messages{end + 1} = ['Python ', pf.version, ' configured (', st.executable, ').'];

  % --- (3) pycparser importable. --------------------------------------------
  if ngen_has_pycparser()
    pf.messages{end + 1} = 'pycparser is importable.';
    pf.ok = true;
    return
  end

  % --- (4) install pycparser on demand (a side effect on the user's Python). -
  if ~AUTOINSTALL
    pf.messages{end + 1} = 'pycparser is not importable and AutoInstall is false; using the .m parser.';
    return
  end
  pf.messages{end + 1} = 'pycparser not found; installing it (pip install pycparser)...';
  cmd = ['"', st.executable, '" -m pip install pycparser'];
  [status, out] = system(cmd);
  if status ~= 0
    pf.messages{end + 1} = ['pip install pycparser failed (exit ', num2str(status), '): ', ...
      strtrim(ngen_first_line(out)), '; using the .m parser.'];
    return
  end
  pf.installed = true;
  if ngen_has_pycparser()
    pf.messages{end + 1} = 'pycparser installed and importable.';
    pf.ok = true;
    return
  end
  pf.messages{end + 1} = 'pycparser still not importable after install; using the .m parser.';
end
%=============================================================================
