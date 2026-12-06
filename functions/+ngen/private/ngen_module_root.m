%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% root = ngen_module_root()
%   Return the ngen module root directory, computed relative to this private
%   helper (which lives in <root>/functions/+ngen/private).
function root = ngen_module_root()
  here = fileparts(mfilename('fullpath'));
  root = fileparts(fileparts(fileparts(here)));
end
%=============================================================================
