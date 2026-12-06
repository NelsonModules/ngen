%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% lines = ngen_inferred_dimension_lines(NGEN_FUNCTION)
%   Emit the INFERRED DIMENSIONS block of the generated builtin: for each
%   VARIABLE carrying a COUNTOF field (an inferred-length parameter), declare a
%   native scratch value initialized to the companion array's element count and
%   expose the SAME native handle (<name>_ptr) a fixed scalar input would, so the
%   call / extern-declaration emitters forward it exactly like an ordinary scalar
%   input with no special case. The length is NOT read from a Nelson input, so
%   nargincheck drops by one per inferred dimension. Emitted after the fixed input
%   reads so the companion ArrayOf is already declared. Empty (and the whole file
%   byte-identical) when the function declares no COUNTOF variable.
function lines = ngen_inferred_dimension_lines(NGEN_FUNCTION)
  lines = {};
  first = true;
  for k = NGEN_FUNCTION.VARIABLES(:)'
    if ~ngen_is_inferred_dimension(k)
      continue
    end
    info = ngen_type_info(k.TYPE);
    companion = char(k.COUNTOF);
    if first
      lines{end + 1} = '';
      lines{end + 1} = '    // INFERRED DIMENSIONS (from a companion array element count)';
      first = false;
    end
    lines{end + 1} = ['    ', info.c_type, ' ', k.NAME, '_value = (', info.c_type, ')', companion, '.elementCount();'];
    lines{end + 1} = ['    ', info.c_type, '* ', k.NAME, '_ptr = &', k.NAME, '_value;'];
  end
  lines = lines(:);
end
%=============================================================================
