%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% [state, message] = ngen_pip_install(EXECUTABLE, PACKAGE, PROBEFCN)
%   Install PACKAGE into the pyenv()-configured interpreter EXECUTABLE with
%   'pip install', then verify it with PROBEFCN (a no-argument function handle
%   that returns true when the package is importable). Returns:
%     state    'installed' when pip succeeded and PROBEFCN() is now true;
%              'failed'    when pip returned non-zero, or the package is still not
%                          importable after a successful install.
%     message  a single-line human-readable trace of what happened.
%   This is the one place ngen shells out to pip; ngen.provision routes both
%   pycparser and libclang through it so the install path is uniform.
function [state, message] = ngen_pip_install(EXECUTABLE, PACKAGE, PROBEFCN)
  pkg = char(PACKAGE);
  cmd = ['"', char(EXECUTABLE), '" -m pip install ', pkg];
  [status, out] = system(cmd);
  if status ~= 0
    state = 'failed';
    message = ['pip install ', pkg, ' failed (exit ', num2str(status), '): ', ...
      strtrim(ngen_first_line(out)), '.'];
    return
  end
  if PROBEFCN()
    state = 'installed';
    message = [pkg, ' installed and importable.'];
  else
    state = 'failed';
    message = [pkg, ' installed but still not importable.'];
  end
end
%=============================================================================
