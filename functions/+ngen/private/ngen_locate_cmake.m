%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% exe = ngen_locate_cmake()
%   Return the cmake found by findcmake, or '' when there is none.
function exe = ngen_locate_cmake()
  [found, exe] = findcmake();
  if ~found
    exe = '';
  end
end
%=============================================================================
