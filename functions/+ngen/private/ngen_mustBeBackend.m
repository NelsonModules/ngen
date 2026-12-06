%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen_mustBeBackend(BACKEND)
%   Validator (usable inside an arguments block) for ngen.fromheader 'Backend'.
%   Accepts (case-insensitive) 'm' (the pure-.m prototype parser, the default),
%   'python' (force the optional pycparser backend, with preflight + auto-install)
%   or 'auto' (use the python backend when the preflight passes, else fall back to
%   the .m parser). Raises ngen:invalidBackend otherwise.
function ngen_mustBeBackend(BACKEND)
  if ~(ischar(BACKEND) || isStringScalar(BACKEND))
    error('ngen:invalidBackend', 'Backend must be ''m'', ''python'' or ''auto''.');
  end
  b = lower(char(BACKEND));
  if ~any(strcmp(b, {'m', 'python', 'auto'}))
    error('ngen:invalidBackend', 'Backend must be ''m'', ''python'' or ''auto''.');
  end
end
%=============================================================================
