%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% tf = ngen_has_pycparser()
%   True when pycparser (the C parser used by the ngen.fromheader python backend)
%   can be imported into the pyenv()-configured interpreter. A pure detection: it
%   only imports, never installs. Shared by ngen_python_preflight and
%   ngen.provision so both agree on whether the C backend is ready.
function tf = ngen_has_pycparser()
  tf = true;
  try
    pyrun('import pycparser');
  catch
    tf = false;
  end
end
%=============================================================================
