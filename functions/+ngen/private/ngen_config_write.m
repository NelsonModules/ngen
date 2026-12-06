%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ok = ngen_config_write(S)
%   Persist the ngen configuration struct S to the configuration file (see
%   ngen_config_path). Best effort: a read-only preferences area must not break
%   the caller, so a failure returns false instead of throwing. Returns true on
%   success.
function ok = ngen_config_write(s)
  arguments
    s struct
  end
  ok = false;
  path = ngen_config_path();
  try
    ngen_txt_to_file(jsonencode(s), path);
    ok = true;
  catch
    ok = false;
  end
end
%=============================================================================
