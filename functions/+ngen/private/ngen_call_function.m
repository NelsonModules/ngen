%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
function txt = ngen_call_function(NGEN_FUNCTION)
  txt = {'    // CALL EXTERN FUNCTION';
  ''};
  txt{end + 1} = '    try';
  txt{end + 1} = '    {';

  if strcmp(ngen_calling(NGEN_FUNCTION), 'byval')
    txt{end + 1} = ngen_call_line_byval(NGEN_FUNCTION);
  else
    txt{end + 1} = ngen_call_line_byref(NGEN_FUNCTION);
  end

  txt{end + 1} = '    }';
  txt{end + 1} = '    catch (const std::runtime_error &e)';
  txt{end + 1} = '    {';
  txt{end + 1} = '        e.what();';
  txt{end + 1} = ['        Error(', '"', NGEN_FUNCTION.SYMBOL, ' function fails.");'];
  txt{end + 1} = '    }';

end
%=============================================================================
% The historical by-reference call line: every variable is passed as a pointer
% (inputs/locals via <name>_ptr, outputs/in_out via <name>_output_ptr) and the
% native return value is ignored.
function t = ngen_call_line_byref(NGEN_FUNCTION)
  if strcmp(NGEN_FUNCTION.LANGUAGE, 'fortran') == true
    t = ['        ', NGEN_FUNCTION.SYMBOL, '_'];
  else
    t = ['        ', NGEN_FUNCTION.SYMBOL];
  end
  t = [t, ' ('];
  for k = NGEN_FUNCTION.VARIABLES(:)'
    info = ngen_type_info(k.TYPE);
    if ngen_is_variadic(k)
      % A variadic argument crosses as (buffer pointer, int count).
      t = [t, ' ', ngen_variadic_call_args(k), ','];
      continue
    end
    if info.is_struct
      % A transparent struct crosses by pointer (&<NAME>_cstruct) for every mode,
      % except a by-value input which passes the C struct itself.
      t = [t, ' ', ngen_struct_call_arg(k)];
      t = [t, ','];
      continue
    end
    if strcmp(k.MODE, 'input')
      t = [t, ' ', k.NAME, '_ptr'];
    end
    if strcmp(k.MODE, 'output')
      t = [t, ' ', k.NAME, '_output_ptr'];
    end
    if strcmp(k.MODE, 'in_out')
      % An opaque handle in_out is echoed: the native call takes the handle
      % pointer (NAME_ptr), not a result buffer.
      if info.is_opaque
        t = [t, ' ', k.NAME, '_ptr'];
      else
        t = [t, ' ', k.NAME, '_output_ptr'];
      end
    end
    if strcmp(k.MODE, 'local')
      t = [t, ' ', k.NAME, '_ptr'];
    end

    t = [t, ','];
  end
  if t(end) == ','
    t= t(1:end - 1);
  end
  t = [t, ');'];
end
%=============================================================================
% The ordinary C (by-value) call line: scalar inputs are dereferenced (passed
% by value), arrays keep their pointer, and the native return value is captured
% into the synthesized scalar output (<name>_output_ptr[0]). The scalar-output
% return target is NOT passed as an argument.
function t = ngen_call_line_byval(NGEN_FUNCTION)
  [retIdx, retName] = ngen_byval_return_variable(NGEN_FUNCTION);
  retIsOpaque = false;
  retIsStruct = false;
  if retIdx > 0
    retInfo = ngen_type_info(NGEN_FUNCTION.VARIABLES(retIdx).TYPE);
    retIsOpaque = retInfo.is_opaque;
    retIsStruct = retInfo.is_struct;
  end
  t = '        ';
  if retIdx > 0
    if retIsStruct
      % Capture the by-value struct return by assignment into the C struct
      % declared in the output-variables section (before the try block); the
      % Nelson struct is built from it in the assign-output section.
      t = [t, retName, '_cstruct = '];
    elseif retIsOpaque
      % Capture the returned raw pointer as a uint64 handle value.
      t = [t, retName, '_output_ptr[0] = (uint64)(uintptr_t)('];
    else
      t = [t, retName, '_output_ptr[0] = '];
    end
  end
  if strcmp(NGEN_FUNCTION.LANGUAGE, 'fortran') == true
    t = [t, NGEN_FUNCTION.SYMBOL, '_'];
  else
    t = [t, NGEN_FUNCTION.SYMBOL];
  end
  t = [t, ' ('];
  idx = 0;
  for k = NGEN_FUNCTION.VARIABLES(:)'
    idx = idx + 1;
    if idx == retIdx
      continue
    end
    info = ngen_type_info(k.TYPE);
    if ngen_is_variadic(k)
      % A variadic argument crosses as (buffer pointer, int count).
      t = [t, ' ', ngen_variadic_call_args(k), ','];
      continue
    end
    if info.is_struct
      % A transparent struct crosses by pointer (&<NAME>_cstruct) for every mode,
      % except a by-value input which passes the C struct itself.
      t = [t, ' ', ngen_struct_call_arg(k)];
      t = [t, ','];
      continue
    end
    if strcmp(k.MODE, 'input')
      if info.is_char || info.is_array || info.is_opaque
        % An opaque handle is already a pointer (NAME_ptr): passed by value, not
        % dereferenced.
        t = [t, ' ', k.NAME, '_ptr'];
      else
        t = [t, ' *', k.NAME, '_ptr'];
      end
    end
    if strcmp(k.MODE, 'output')
      t = [t, ' ', k.NAME, '_output_ptr'];
    end
    if strcmp(k.MODE, 'in_out')
      if info.is_opaque
        t = [t, ' ', k.NAME, '_ptr'];
      else
        t = [t, ' ', k.NAME, '_output_ptr'];
      end
    end
    if strcmp(k.MODE, 'local')
      t = [t, ' ', k.NAME, '_ptr'];
    end
    t = [t, ','];
  end
  if t(end) == ','
    t = t(1:end - 1);
  end
  if retIsOpaque
    t = [t, '));'];
  else
    t = [t, ');'];
  end
end
%=============================================================================
% The native call argument for a transparent-struct VARIABLE: the C struct by
% value (<NAME>_cstruct) for a by-value input, otherwise its address
% (&<NAME>_cstruct) - the pointer form used for a const-pointer input, a
% pointer-filled output and an in_out struct.
function a = ngen_struct_call_arg(VARIABLE)
  S = ngen_struct_desc(VARIABLE);
  if strcmp(S.PASS, 'value') && strcmp(VARIABLE.MODE, 'input')
    a = [VARIABLE.NAME, '_cstruct'];
  else
    a = ['&', VARIABLE.NAME, '_cstruct'];
  end
end
%=============================================================================
% The native call arguments for a VARIADIC VARIABLE: the collect buffer pointer
% plus the element count, matching the (const <c_type>* / <c_type>*, int) pair
% declared in the extern signature. An input borrows <NAME>_ptr; an output
% borrows <NAME>_output_ptr.
function a = ngen_variadic_call_args(VARIABLE)
  if strcmp(VARIABLE.MODE, 'output')
    a = [VARIABLE.NAME, '_output_ptr, (int)', VARIABLE.NAME, '_count'];
  else
    a = [VARIABLE.NAME, '_ptr, (int)', VARIABLE.NAME, '_count'];
  end
end
%=============================================================================
