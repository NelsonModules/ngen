%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% tf = ngen_is_variadic(VARIABLE)
%   True when VARIABLE carries the optional logical VARIADIC field set true. A
%   VARIADIC input VARIABLE is a trailing varargin (zero-or-more trailing
%   arguments of the declared scalar TYPE, collected into a native buffer); a
%   VARIADIC output VARIABLE is a trailing varargout (a nargout-dependent number
%   of scalar outputs). The field is optional: a descriptor without it (every
%   pre-existing descriptor) is treated as non-variadic, so the generated output
%   stays byte-identical.
function tf = ngen_is_variadic(VARIABLE)
  tf = false;
  if isfield(VARIABLE, 'VARIADIC') && ~isempty(VARIABLE.VARIADIC)
    tf = logical(VARIABLE.VARIADIC);
  end
end
%=============================================================================
