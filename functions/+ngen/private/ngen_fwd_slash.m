%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% p = ngen_fwd_slash(p)
%   Normalize a path to forward slashes so generated command lines and
%   comparisons are platform-uniform.
function p = ngen_fwd_slash(p)
  p = strrep(char(p), '\', '/');
end
%=============================================================================
