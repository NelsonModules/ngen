%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% tf = ngen_is_provision_option(NAME)
%   True when NAME (char) is one of ngen.provision's name-value option names
%   (case-insensitive). Used by ngen.provision to tell an option name apart from
%   a bare leading action token: 'ngen.provision(''CppSupport'', true)' has no
%   action (option name first), whereas 'ngen.provision(''check'')' has one.
function tf = ngen_is_provision_option(NAME)
  tf = false;
  if ~(ischar(NAME) || (isstring(NAME) && isscalar(NAME)))
    return
  end
  tf = any(strcmpi(char(NAME), {'CppSupport', 'AutoInstall'}));
end
%=============================================================================
