%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% tf = ngen_is_inferred_dimension(VARIABLE)
%   True when VARIABLE carries a non-empty COUNTOF field naming a companion array
%   variable. Such a VARIABLE is a length / dimension parameter whose value is
%   inferred from the companion array's element count at the call site: it becomes
%   a generated LOCAL (n = <companion>.elementCount()) forwarded to the native
%   call, NOT a Nelson input, so nargincheck drops by one. The field is optional:
%   a descriptor without it (every pre-existing descriptor) is treated as an
%   ordinary variable, so the generated output stays byte-identical.
function tf = ngen_is_inferred_dimension(VARIABLE)
  tf = false;
  if isfield(VARIABLE, 'COUNTOF') && ~isempty(VARIABLE.COUNTOF)
    tf = true;
  end
end
%=============================================================================
