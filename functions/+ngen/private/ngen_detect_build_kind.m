%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% kind = ngen_detect_build_kind(MODULEDIR)
%   Determine what ngen.build should compile in MODULEDIR:
%     'nflow'   when library.json declares a non-empty "native" field
%               (an nflow block plugin library);
%     'builtin' when module.json declares "builtin": true
%               (a Nelson builtin module).
%   Raises ngen:nothingToBuild when neither descriptor applies.
function kind = ngen_detect_build_kind(moduleDir)
  libjson = [moduleDir, '/library.json'];
  if isfile(libjson)
    d = jsondecode(libjson, '-file');
    if isfield(d, 'native') && ~isempty(d.native)
      kind = 'nflow';
      return
    end
  end
  modjson = [moduleDir, '/module.json'];
  if isfile(modjson)
    d = jsondecode(modjson, '-file');
    if isfield(d, 'builtin') && ~isempty(d.builtin) && all(logical(d.builtin))
      kind = 'builtin';
      return
    end
  end
  error('ngen:nothingToBuild', 'nothing to build in "%s": expected a library.json with a "native" field (nflow plugin) or a module.json with "builtin": true (builtin module).', moduleDir);
end
%=============================================================================
