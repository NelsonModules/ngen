%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ns = ngen_namespace_from_cppfunc(CPPFUNC)
%   Recover the NELSON_NAMESPACE from a fully-qualified gateway function name as
%   emitted by ngen_generate_gateway_cpp: 'Nelson::<NS>Gateway::<name>Builtin'
%   yields <NS>, while 'Nelson::<name>Builtin' (no namespace) yields ''.
function ns = ngen_namespace_from_cppfunc(cppFunc)
  ns = '';
  tok = regexp(cppFunc, '^Nelson::([A-Za-z0-9_]+)Gateway::', 'tokens');
  if ~isempty(tok)
    ns = tok{1}{1};
  end
end
%=============================================================================
