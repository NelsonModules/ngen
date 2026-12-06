%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
addpath([modulepath('ngen'), '/functions'], '-frozen');
if isdir([modulepath('ngen'), '/locale'])
  [status, message] = i18nHelpers('register', 'ngen', modulepath('ngen'));
  if ~status
    warning(message);
  end
end
%=============================================================================
