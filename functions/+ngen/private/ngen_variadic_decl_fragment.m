%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% frag = ngen_variadic_decl_fragment(VARIABLE)
%   The extern-signature fragment for a VARIADIC VARIABLE: a scalar variadic is
%   marshalled as a contiguous native buffer plus an element count, so the native
%   symbol receives two arguments - a pointer to the buffer and an int count:
%     variadic input  -> 'const <c_type> *NAME, int NAME_count'
%     variadic output -> ' <c_type> *NAME, int NAME_count'
%   Shared by the by-value and by-reference extern declarations.
function frag = ngen_variadic_decl_fragment(VARIABLE)
  info = ngen_type_info(VARIABLE.TYPE);
  NAME = toupper(VARIABLE.NAME);
  if strcmp(VARIABLE.MODE, 'input')
    frag = ['const ', info.c_type, ' *', NAME, ', int ', NAME, '_count'];
  else
    frag = [' ', info.c_type, ' *', NAME, ', int ', NAME, '_count'];
  end
end
%=============================================================================
