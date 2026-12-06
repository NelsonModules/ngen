%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen_mustBeProvisionAction(ACTION)
%   Validator for ngen.provision's optional leading action token. Accepts (lower
%   case) 'ensure' (the default: check and, when AutoInstall is true, install the
%   missing optional Python packages) or 'check' (diagnose only, install nothing).
%   Raises the public ngen:invalidAction identifier otherwise.
function ngen_mustBeProvisionAction(ACTION)
  if ~(ischar(ACTION) || (isstring(ACTION) && isscalar(ACTION)))
    error('ngen:invalidActionActionEnsureCheck', 'Action must be ''ensure'' or ''check''.');
  end
  a = lower(char(ACTION));
  if ~any(strcmp(a, {'ensure', 'check'}))
    error('ngen:invalidActionUnknownNgenProvisionAction', 'Unknown ngen.provision action ''%s''; expected ''ensure'' or ''check''.', char(ACTION));
  end
end
%=============================================================================
