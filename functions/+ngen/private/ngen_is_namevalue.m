%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% tf = ngen_is_namevalue(VARIABLE)
%   True when VARIABLE carries the optional logical NAMEVALUE field set true. A
%   NAMEVALUE input VARIABLE is a trailing named option ('Name', value) of a
%   scalar numeric / char / logical TYPE with a DEFAULT: the generated builtin
%   collects the trailing name/value pairs, matches names, applies defaults and
%   type-checks the values into a native scratch variable BEFORE the fixed
%   positional inputs are handled. The field is optional: a descriptor without it
%   (every pre-existing descriptor) is treated as non-option, so the generated
%   output stays byte-identical.
function tf = ngen_is_namevalue(VARIABLE)
  tf = false;
  if isfield(VARIABLE, 'NAMEVALUE') && ~isempty(VARIABLE.NAMEVALUE)
    tf = logical(VARIABLE.NAMEVALUE);
  end
end
%=============================================================================
