%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% s = ngen_num_to_c(X)
%   Format a real scalar X as a C/C++ double literal. Integer-valued numbers get
%   a trailing ".0" (e.g. 2 -> "2.0") so the literal is unambiguously double;
%   other values are printed with enough precision to round-trip and always keep
%   a decimal point or exponent.
function s = ngen_num_to_c(x)
  x = double(x);
  x = x(1);
  if ~isfinite(x)
    if isnan(x)
      s = 'NAN';
    elseif x > 0
      s = 'INFINITY';
    else
      s = '-INFINITY';
    end
    return
  end
  if x == floor(x) && abs(x) < 1e15
    s = sprintf('%.1f', x);
    return
  end
  s = sprintf('%.17g', x);
  if isempty(regexp(s, '[.eE]', 'once'))
    s = [s, '.0'];
  end
end
%=============================================================================
