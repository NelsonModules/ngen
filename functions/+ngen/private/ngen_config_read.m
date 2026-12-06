%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% s = ngen_config_read()
%   Read the whole ngen configuration as a struct. Every access is guarded, so a
%   missing OR corrupt configuration file simply yields an empty struct and never
%   throws. Only known string-valued keys are kept; anything else in the file is
%   ignored, so a stray/legacy entry can never leak into scaffolding.
function s = ngen_config_read()
  s = struct();
  path = ngen_config_path();
  if ~isfile(path)
    return
  end
  try
    raw = jsondecode(fileread(path));
  catch
    return
  end
  if ~isstruct(raw)
    return
  end
  known = ngen_config_known_keys();
  for k = 1:numel(known)
    key = known{k};
    if isfield(raw, key) && (ischar(raw.(key)) || isStringScalar(raw.(key)))
      value = char(raw.(key));
      if ~isempty(value)
        s.(key) = value;
      end
    end
  end
end
%=============================================================================
