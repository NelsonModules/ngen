%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% txt = ngen_variable_by_type(VARIABLE, withLocal)
%   Emit the native (extern) function-signature fragment for one VARIABLE, e.g.
%   ' int *A', 'const double *X', ' const char *TXT'. Table-driven via
%   ngen_type_info; the historical const-ness and leading-space conventions are
%   preserved exactly:
%     - array input          -> 'const <c_type> *NAME'
%     - scalar input / output / in_out / local -> ' <c_type> *NAME'
%     - character (input)    -> ' const char *NAME' (bespoke)
function txt = ngen_variable_by_type(VARIABLE, withLocal)
  txt = '';
  MODE = VARIABLE.MODE;
  if strcmp(MODE, 'local') && ~withLocal
    return
  end
  NAME = toupper(VARIABLE.NAME);
  info = ngen_type_info(VARIABLE.TYPE);

  if info.is_opaque
    % An opaque handle is the raw pointer itself (void*), passed by value; it is
    % never a pointer-to-value like the other by-reference arguments.
    txt = [' ', info.c_type, ' ', NAME];
    return
  end

  if info.is_struct
    % A transparent struct crosses the ABI by pointer ('const Config*' input,
    % 'Config*' output / in_out) or by value ('Config' input). The concrete C
    % struct name comes from the VARIABLE's STRUCT descriptor.
    S = ngen_struct_desc(VARIABLE);
    if strcmp(S.PASS, 'value')
      txt = [' ', S.NAME, ' ', NAME];
    elseif strcmp(MODE, 'input')
      txt = ['const ', S.NAME, ' *', NAME];
    else
      txt = [' ', S.NAME, ' *', NAME];
    end
    return
  end

  if info.is_char
    % Character keeps its bespoke spelling (const char* on input, char* otherwise;
    % the local form carries an extra space, matching the historical emitter).
    if strcmp(MODE, 'input')
      txt = [' const char *', NAME];
    elseif strcmp(MODE, 'local')
      txt = [' char * ', NAME];
    else
      txt = [' char *', NAME];
    end
    return
  end

  if strcmp(MODE, 'input') && info.is_array
    txt = ['const ', info.c_type, ' *', NAME];
  else
    txt = [' ', info.c_type, ' *', NAME];
  end
end
%=============================================================================
