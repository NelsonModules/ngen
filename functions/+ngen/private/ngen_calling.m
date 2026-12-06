%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% calling = ngen_calling(NGEN_FUNCTION)
%   Resolve the calling convention of a function descriptor. Returns the
%   optional CALLING field when present and non-empty, otherwise the default
%   'byref' (the historical Fortran/by-reference ABI). A descriptor without a
%   CALLING field therefore generates byte-identical output to previous ngen
%   versions. 'byval' selects the ordinary C native ABI (scalar inputs passed
%   by value, the native return value captured into the synthesized output).
function calling = ngen_calling(NGEN_FUNCTION)
  calling = 'byref';
  if isfield(NGEN_FUNCTION, 'CALLING') && ~isempty(NGEN_FUNCTION.CALLING) && ischar(NGEN_FUNCTION.CALLING)
    calling = NGEN_FUNCTION.CALLING;
  end
end
%=============================================================================
