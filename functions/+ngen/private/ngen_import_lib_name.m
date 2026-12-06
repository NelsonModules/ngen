%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% name = ngen_import_lib_name(MODULE)
%   Return the platform file name of a Nelson import library for the given
%   short module name, e.g. 'Types' -> 'libnlsTypes.lib' on Windows,
%   'libnlsTypes.dylib' on macOS, 'libnlsTypes.so' elsewhere.
function name = ngen_import_lib_name(shortName)
  if ispc()
    ext = '.lib';
  elseif ismac()
    ext = '.dylib';
  else
    ext = '.so';
  end
  name = ['libnls', char(shortName), ext];
end
%=============================================================================
