%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% tf = ngen_internal_module_is_wired(NELSON_ROOT, NAME)
%   Return true if a module named NAME is already registered in the Nelson
%   build (checked against modules/modules.m.in, the canonical module registry).
function tf = ngen_internal_module_is_wired(NELSON_ROOT, NAME)
  tf = false;
  modulesMFile = [NELSON_ROOT, '/modules/modules.m.in'];
  if ~isfile(modulesMFile)
    return;
  end
  content = fileread(modulesMFile);
  pattern = ['{\s*''', NAME, '''\s*,'];
  tf = ~isempty(regexp(content, pattern, 'once'));
end
%=============================================================================
