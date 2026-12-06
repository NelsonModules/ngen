%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen_run_build_step(CMD, LABEL)
%   Run a shell command that is part of the build pipeline. On a non-zero exit
%   status, raise ngen:buildStepFailed with the command output so the
%   caller sees the toolchain diagnostics.
function ngen_run_build_step(cmd, label)
  [st, out] = system(cmd);
  if st ~= 0
    error('ngen:buildStepFailed', '%s failed (status %d):\n%s', label, st, out);
  end
end
%=============================================================================
