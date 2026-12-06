%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% value = ngen_config_default(NAME, FALLBACK)
%   Resolve a scaffolding default: return the persistent ngen configuration value
%   for the key NAME when the user has SET one (a non-empty string), otherwise
%   return FALLBACK unchanged. This is the single hook the scaffolding verbs read
%   so a configured preference fills a value the caller omitted.
%
%   CRITICAL invariant: when the configuration is unset (or the key absent) this
%   returns FALLBACK byte-for-byte, so the generated output is identical to a
%   build with no configuration at all. The configuration only ever FILLS a value
%   the caller left empty; it never overrides an explicit argument (the callers
%   apply this default only when their option is empty).
function value = ngen_config_default(name, fallback)
  value = fallback;
  try
    s = ngen_config_read();
  catch
    return
  end
  key = char(name);
  if isfield(s, key)
    v = char(s.(key));
    if ~isempty(v)
      value = v;
    end
  end
end
%=============================================================================
