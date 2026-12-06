%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen_mustBeNelsonTree(NELSON_ROOT)
%   Validator (usable inside an arguments block) that accepts only a character
%   vector or string scalar pointing at an existing Nelson source tree (a
%   directory that contains modules/CMakeLists.txt). Raises the public
%   ngen:notANelsonTree identifier so the module contract is preserved.
function ngen_mustBeNelsonTree(NELSON_ROOT)
  if ~(ischar(NELSON_ROOT) || isStringScalar(NELSON_ROOT))
    error('ngen:notANelsonTreeNelsonRootExistingNelson2', 'NELSON_ROOT must be an existing Nelson source tree.');
  end
  NELSON_ROOT = char(NELSON_ROOT);
  if ~isdir(NELSON_ROOT) || ~isfile([NELSON_ROOT, '/modules/CMakeLists.txt'])
    error('ngen:notANelsonTreeNelsonRootExistingNelson', 'NELSON_ROOT must be an existing Nelson source tree (modules/CMakeLists.txt not found).');
  end
end
%=============================================================================
