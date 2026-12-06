%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
function txt = ngen_assign_output_variables(NGEN_FUNCTION)
  txt = {'    // ASSIGN OUTPUT VARIABLES';
  ''};
  n = 0;
  for k = NGEN_FUNCTION.VARIABLES(:)'
    if strcmp(k.MODE, 'output') || strcmp(k.MODE, 'in_out')
      if ngen_is_variadic(k)
        % A trailing varargout is pushed after the fixed outputs (see below).
        continue
      end
      info = ngen_type_info(k.TYPE);
      if info.is_struct
        % Transparent struct output / in_out: build the returned Nelson scalar
        % struct from the (native-filled or value-returned) C struct, then push.
        txt = [txt; ngen_struct_writeback_lines(k.NAME, ngen_struct_desc(k))];
      end
      txt{end + 1} = ['    if (nLhs > ', int2str(n), ')'];
      txt{end + 1} = '    {';
      txt{end + 1} = ['        retval << ', k.NAME, '_output;'];
      txt{end + 1} = '    }';
      n = n + 1;
    end
  end
  % VARIADIC OUTPUT (varargout): push each buffer element as a scalar output,
  % after the fixed outputs. retval was reserved (not sized) to nLhs, so these
  % appends land in the trailing slots.
  vout = ngen_variadic_output_variable(NGEN_FUNCTION);
  if ~isempty(vout)
    txt = [txt; ngen_variadic_output_assign_lines(vout)];
  end
end
%=============================================================================
% Push each variadic-output buffer element as a Nelson scalar (via the type's
% scalar constructor) onto retval.
function lines = ngen_variadic_output_assign_lines(VARIABLE)
  info = ngen_type_info(VARIABLE.TYPE);
  name = VARIABLE.NAME;
  lines = {};
  lines{end + 1} = '';
  lines{end + 1} = ['    // VARIADIC OUTPUT ASSIGN ', name, ' (varargout)'];
  lines{end + 1} = ['    for (indexType ', name, '_k = 0; ', name, '_k < ', name, '_count; ++', name, '_k)'];
  lines{end + 1} = '    {';
  lines{end + 1} = ['        retval << ArrayOf::', info.scalar_ctor, '(', name, '_buffer[(size_t)', name, '_k]);'];
  lines{end + 1} = '    }';
  lines = lines(:);
end
%=============================================================================
