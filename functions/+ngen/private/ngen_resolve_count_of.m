%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% out = ngen_resolve_count_of(expr)
%   Resolve a 'count_of(NAME)' token in a dimension expression to the C++ element
%   count of the companion ArrayOf ('NAME.elementCount()'), so a DIMENSIONS /
%   DIMENSION_N entry may size an array from a companion array's element count. An
%   expression without a 'count_of(...)' token is returned verbatim, keeping every
%   pre-existing dimension expression (and the whole generated file) byte-identical.
function out = ngen_resolve_count_of(expr)
  out = expr;
  if ~ischar(out) || isempty(out)
    return
  end
  if isempty(strfind(out, 'count_of'))
    return
  end
  out = regexprep(out, 'count_of\(\s*([A-Za-z_][A-Za-z0-9_]*)\s*\)', '$1.elementCount()');
end
%=============================================================================
