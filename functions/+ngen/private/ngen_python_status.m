%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% st = ngen_python_status()
%   Detect the Python environment ngen's optional backends rely on, WITHOUT any
%   side effect (no import, no install). This is the single source of truth the
%   lazy preflights (ngen_python_preflight, ngen_clang_preflight) and the explicit
%   ngen.provision verb share, so they always agree on whether Python is usable.
%
%   Returns a struct ST with fields:
%     python_engine  true when the pyenv builtin is present (python_engine built
%                    into this Nelson).
%     available      true when python_engine is present AND a Python interpreter
%                    is configured through pyenv (a valid Status and a real
%                    executable file on disk).
%     executable     the configured Python executable (char), or ''.
%     version        the configured Python version (char), or ''.
%     status         the pyenv Status (char), or ''.
function st = ngen_python_status()
  st = struct('python_engine', false, 'available', false, ...
    'executable', '', 'version', '', 'status', '');
  if exist('pyenv') == 0
    return
  end
  st.python_engine = true;
  pe = [];
  try
    pe = pyenv();
  catch
    return
  end
  st.status = char(pe.Status);
  st.executable = char(pe.Executable);
  st.version = char(pe.Version);
  okStatus = strcmp(st.status, 'NotLoaded') || strcmp(st.status, 'Loaded');
  st.available = okStatus && ~isempty(st.executable) && isfile(st.executable);
end
%=============================================================================
