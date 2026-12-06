%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% p = ngen_config_path()
%   Resolve the path of the ngen persistent configuration file. The environment
%   variable NGEN_CONFIG_FILE, when set to a non-empty value, overrides the
%   location (used by the tests to isolate their writes from the real user
%   preferences, and by ngen.diff / ngen.status / test_ngen_golden to force an
%   EMPTY config so generated output stays deterministic). Otherwise the file
%   lives under the Nelson preferences directory (prefdir()), falling back to
%   tempdir() when prefdir() is unavailable.
function p = ngen_config_path()
  override = '';
  try
    override = getenv('NGEN_CONFIG_FILE');
  catch
    override = '';
  end
  if ~isempty(override)
    p = ngen_fwd_slash(char(override));
    return
  end
  base = tempdir();
  try
    d = prefdir();
    if ~isempty(d) && isdir(d)
      base = d;
    end
  catch
    base = tempdir();
  end
  p = [ngen_fwd_slash(base), '/ngen_config.json'];
end
%=============================================================================
