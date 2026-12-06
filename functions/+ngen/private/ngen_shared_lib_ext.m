%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ext = ngen_shared_lib_ext()
%   Return the loadable shared-library extension for the current platform
%   ('.dll' on Windows, '.dylib' on macOS, '.so' elsewhere).
function ext = ngen_shared_lib_ext()
  if ispc()
    ext = '.dll';
  elseif ismac()
    ext = '.dylib';
  else
    ext = '.so';
  end
end
%=============================================================================
