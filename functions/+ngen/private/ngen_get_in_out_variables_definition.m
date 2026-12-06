%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Emit the read+write path for every 'in_out' VARIABLE: fetch argIn[i], promote,
% clone into a single-owner buffer (so writes do not alias the caller's data)
% and expose a native pointer. Table-driven via ngen_type_info.
function txt = ngen_get_in_out_variables_definition(NGEN_FUNCTION)
  txt = {'    // IN/OUT VARIABLES';
  ''};
  n = 0;
  for k = NGEN_FUNCTION.VARIABLES(:)'
    if strcmp(k.MODE, 'input')
      n = n + 1;
    end
    if strcmp(k.MODE, 'in_out')
      info = ngen_type_info(k.TYPE);
      txt{end + 1} = ['    ArrayOf ', k.NAME, ' = argIn[', int2str(n), '];'];
      txt{end + 1} = ['    Dimensions dims', k.NAME, ' = ', k.NAME, '.dimensions();'];

      if info.is_struct
        % Transparent struct in_out: read each flat scalar field into a C struct
        % (<NAME>_cstruct); the native call fills it through a pointer and the
        % (updated) fields are written back into <NAME>_output after the call.
        txt = [txt; ngen_struct_read_lines(k.NAME, ngen_struct_desc(k))];
        n = n + 1;
        continue
      end

      if info.is_opaque
        % Opaque handle in_out: read the handle, pass it by value to the native
        % call, and echo the (unchanged) handle back as the output. A by-value
        % pointer cannot be reassigned by the callee, so in/out is an echo.
        txt{end + 1} = ['    uint64 ',  k.NAME, '_handle = ', k.NAME, '.asUint64Scalar();'];
        txt{end + 1} = ['    ', info.c_type, ' ',  k.NAME, '_ptr = (', info.c_type, ')(uintptr_t)', k.NAME, '_handle;'];
        txt{end + 1} = ['    ArrayOf ', k.NAME, '_output = ArrayOf::uint64Scalar(', k.NAME, '_handle);'];
        n = n + 1;
        continue
      end

      if ~info.is_char
        txt{end + 1} = ['    ', k.NAME, '.promoteType(', info.nelson_type, ');'];
      end

      txt{end + 1} = ['    ArrayOf ', k.NAME, '_output = ', k.NAME, ';'];
      txt{end + 1} = ['    ', k.NAME, '_output.ensureSingleOwner();'];

      if info.is_char
        txt{end + 1} = ['    std::string ',  k.NAME, '_input_string', ' = ', k.NAME, '.asUtf8String();'];
        txt{end + 1} = ['    const char* ',  k.NAME, '_ptr', ' = ', k.NAME, '_input_string.c_str();'];
      else
        txt{end + 1} = ['    ', info.c_type, ' *', k.NAME, '_output_ptr = (', info.c_type, '*)', k.NAME, '_output.dataPointer();'];
      end

      n = n + 1;
    end
  end
end
%=============================================================================
