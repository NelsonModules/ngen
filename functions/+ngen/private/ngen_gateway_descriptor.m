%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% d = ngen_gateway_descriptor(NAME, NAMESPACE, MODULENAME, NIN, NOUT)
%   Build a minimal descriptor carrying only the fields ngen_generate_gateway_cpp
%   consumes: NELSON_NAME, NELSON_NAMESPACE, MODULE_NAME and a VARIABLES array
%   fabricated so that ngen_nargin/ngen_nargout yield exactly NIN/NOUT. Used by
%   ngen.addbuiltin to reconstruct already-generated builtins (whose original
%   VARIABLES are no longer available) so the union Gateway.cpp reproduces their
%   table rows unchanged.
function d = ngen_gateway_descriptor(name, namespace, moduleName, nIn, nOut)
  d = struct();
  d.NELSON_NAME = char(name);
  d.NELSON_NAMESPACE = char(namespace);
  d.MODULE_NAME = char(moduleName);
  V = struct([]);
  idx = 0;
  for k = 1:nIn
    idx = idx + 1;
    V(idx).NAME = ['in', int2str(k)];
    V(idx).TYPE = 'integer';
    V(idx).MODE = 'input';
  end
  for k = 1:nOut
    idx = idx + 1;
    V(idx).NAME = ['out', int2str(k)];
    V(idx).TYPE = 'integer';
    V(idx).MODE = 'output';
  end
  d.VARIABLES = V;
end
%=============================================================================
