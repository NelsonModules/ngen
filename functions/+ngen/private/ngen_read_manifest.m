%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% [manifest, ok, err] = ngen_read_manifest(MODULEDIR)
%   Read and decode MODULEDIR/module.json. Returns the decoded struct in
%   MANIFEST, OK true on success. On failure OK is false and ERR carries a short
%   reason (missing file, or invalid JSON); MANIFEST is then struct([]).
function [manifest, ok, err] = ngen_read_manifest(moduleDir)
  manifest = struct([]);
  ok = false;
  err = '';
  jsonPath = [ngen_fwd_slash(moduleDir), '/module.json'];
  if ~isfile(jsonPath)
    err = 'module.json is missing.';
    return
  end
  try
    manifest = jsondecode(jsonPath, '-file');
  catch
    err = 'module.json is not valid JSON.';
    return
  end
  if ~isstruct(manifest)
    manifest = struct([]);
    err = 'module.json does not decode to an object.';
    return
  end
  ok = true;
end
%=============================================================================
