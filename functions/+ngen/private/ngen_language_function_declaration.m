%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
function txt = ngen_language_function_declaration(NGEN_FUNCTION)
  if strcmp(ngen_calling(NGEN_FUNCTION), 'byval')
    txt = ngen_language_function_declaration_byval(NGEN_FUNCTION);
    return
  end
  txt = '';
  if strcmp(NGEN_FUNCTION.LANGUAGE, 'fortran') == true
    txt = ['int ', NGEN_FUNCTION.SYMBOL, '_'];
  else
    txt = ['int ', NGEN_FUNCTION.SYMBOL];
  end
  txt = [txt, ' ('];
  for k = NGEN_FUNCTION.VARIABLES(:)'
    if ngen_is_variadic(k)
      txt = [txt, ngen_variadic_decl_fragment(k), ','];
      continue
    end
    txt = [txt, ngen_variable_by_type(k, true), ','];
  end
  if txt(end) == ','
    txt = txt(1:end - 1);
  end
  txt = [txt, ')'];
end
%=============================================================================
% Extern declaration for the ordinary C (by-value) ABI: the real return type
% (the scalar output's C type, or 'void' when the native return is unused),
% scalar inputs passed BY VALUE, arrays passed as pointers, and the synthesized
% scalar-output (return target) is NOT a parameter.
function txt = ngen_language_function_declaration_byval(NGEN_FUNCTION)
  [retIdx, ~] = ngen_byval_return_variable(NGEN_FUNCTION);
  if retIdx > 0
    retInfo = ngen_type_info(NGEN_FUNCTION.VARIABLES(retIdx).TYPE);
    if retInfo.is_struct
      % A struct returned by value: the native return type is the C struct name.
      retType = ngen_struct_desc(NGEN_FUNCTION.VARIABLES(retIdx)).NAME;
    else
      retType = retInfo.c_type;
    end
  else
    retType = 'void';
  end
  if strcmp(NGEN_FUNCTION.LANGUAGE, 'fortran') == true
    txt = [retType, ' ', NGEN_FUNCTION.SYMBOL, '_'];
  else
    txt = [retType, ' ', NGEN_FUNCTION.SYMBOL];
  end
  txt = [txt, ' ('];
  idx = 0;
  for k = NGEN_FUNCTION.VARIABLES(:)'
    idx = idx + 1;
    if idx == retIdx
      continue
    end
    if ngen_is_variadic(k)
      txt = [txt, ngen_variadic_decl_fragment(k), ','];
      continue
    end
    frag = ngen_byval_param_by_type(k);
    if isempty(frag)
      continue
    end
    txt = [txt, frag, ','];
  end
  if txt(end) == ','
    txt = txt(1:end - 1);
  end
  txt = [txt, ')'];
end
%=============================================================================
% One extern-signature fragment for the by-value ABI:
%   scalar input           -> ' <c_type> NAME'   (by value)
%   array input            -> 'const <c_type> *NAME'
%   character input        -> ' const char *NAME'
%   array output / in_out / local -> ' <c_type> *NAME' (pointer)
function frag = ngen_byval_param_by_type(VARIABLE)
  frag = '';
  MODE = VARIABLE.MODE;
  NAME = toupper(VARIABLE.NAME);
  info = ngen_type_info(VARIABLE.TYPE);
  if info.is_opaque
    % An opaque handle is always the raw pointer passed by value (void*), for
    % every mode (input / in_out / local); the return handle is captured
    % separately and is never a parameter.
    frag = [' ', info.c_type, ' ', NAME];
    return
  end
  if info.is_struct
    % A transparent struct parameter: by pointer ('const Config*' input,
    % 'Config*' output / in_out) or by value ('Config' input). A value-returned
    % struct is captured separately and is never a parameter (handled by the
    % return-variable skip in ngen_byval_return_variable).
    S = ngen_struct_desc(VARIABLE);
    if strcmp(S.PASS, 'value')
      frag = [' ', S.NAME, ' ', NAME];
    elseif strcmp(MODE, 'input')
      frag = ['const ', S.NAME, ' *', NAME];
    else
      frag = [' ', S.NAME, ' *', NAME];
    end
    return
  end
  if info.is_char
    frag = [' const char *', NAME];
    return
  end
  if strcmp(MODE, 'input')
    if info.is_array
      frag = ['const ', info.c_type, ' *', NAME];
    else
      frag = [' ', info.c_type, ' ', NAME];
    end
  else
    % output (array), in_out, local: a native pointer argument.
    frag = [' ', info.c_type, ' *', NAME];
  end
end
%=============================================================================
