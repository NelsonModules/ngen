%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Emit the read path for every 'input' VARIABLE: fetch argIn[i], promote to the
% target Nelson class and borrow a native pointer. Table-driven via
% ngen_type_info; scalars and arrays share the same pointer read. 'character'
% keeps its bespoke UTF-8 read.
function txt = ngen_get_input_variables_definition(NGEN_FUNCTION)
  txt = {'    // INPUT VARIABLES';
  ''};
  % NAME-VALUE OPTIONS: normalized at the top, before the fixed positional reads.
  % Each option exposes the same native handles a fixed scalar input would, so
  % the call / declaration emitters need no name-value special case. Empty (and
  % byte-identical) when the function declares no NAMEVALUE option.
  nvLines = ngen_namevalue_normalization_lines(NGEN_FUNCTION, ngen_nargin(NGEN_FUNCTION));
  if ~isempty(nvLines)
    txt = [txt; nvLines; {''}];
  end
  n = 0;
  for k = NGEN_FUNCTION.VARIABLES(:)'
    if strcmp(k.MODE, 'input')
      if ngen_is_namevalue(k)
        % A trailing name-value option is normalized above and consumes no fixed
        % positional slot, so it is skipped in the fixed-input read loop.
        continue
      end
      if ngen_is_inferred_dimension(k)
        % An inferred-length parameter (COUNTOF) is a generated local computed
        % from its companion array (see below); it is not a Nelson input and
        % consumes no fixed positional slot.
        continue
      end
      if ngen_is_variadic(k)
        % A trailing varargin is emitted after the fixed inputs (see below); its
        % positional slot count (n) is the offset where the tail begins.
        continue
      end
      txt{end + 1} = ['    ArrayOf ', k.NAME, ' = argIn[', int2str(n), '];'];
      txt{end + 1} = ['    Dimensions dims', k.NAME, ' = ', k.NAME, '.dimensions();'];

      info = ngen_type_info(k.TYPE);
      if info.is_struct
        % Transparent struct input: validate the scalar struct and read each
        % flat scalar field into a C struct (<NAME>_cstruct).
        txt = [txt; ngen_struct_read_lines(k.NAME, ngen_struct_desc(k))];
      elseif info.is_opaque
        % Opaque handle input: read the uint64 scalar and cast it back to the
        % raw C pointer the native ABI expects.
        txt{end + 1} = ['    uint64 ',  k.NAME, '_handle = ', k.NAME, '.asUint64Scalar();'];
        txt{end + 1} = ['    ', info.c_type, ' ',  k.NAME, '_ptr = (', info.c_type, ')(uintptr_t)', k.NAME, '_handle;'];
      elseif info.is_char
        txt{end + 1} = ['    std::string ',  k.NAME, '_string', ' = ', k.NAME, '.asUtf8String();'];
        txt{end + 1} = ['    const char* ',  k.NAME, '_ptr', ' = ', k.NAME, '_string.c_str();'];
      else
        txt{end + 1} = ['    ', k.NAME, '.promoteType(', info.nelson_type, ');'];
        txt{end + 1} = ['    ', info.c_type, ' *',  k.NAME, '_ptr = (', info.c_type, '*)', k.NAME, '.dataPointer();'];
      end
      n = n + 1;
    end
    if strcmp(k.MODE, 'in_out')
      n = n + 1;
    end
  end
  % INFERRED DIMENSIONS (COUNTOF): compute each inferred length from its companion
  % array's element count. Emitted after the fixed reads so every companion
  % ArrayOf is already declared. Empty (byte-identical) when none is declared.
  txt = [txt; ngen_inferred_dimension_lines(NGEN_FUNCTION)];
  % VARIADIC INPUT (varargin): collect the trailing scalar arguments [n .. end)
  % into a contiguous native buffer. n is the number of fixed positional inputs.
  vin = ngen_variadic_input_variable(NGEN_FUNCTION);
  if ~isempty(vin)
    txt = [txt; ngen_variadic_input_lines(vin, n)];
  end
end
%=============================================================================
% Emit the collect loop for a variadic input: read each trailing scalar argIn
% (from index NFIXED onward), require it scalar, promote to the declared class
% and store the value into <NAME>_buffer; <NAME>_ptr borrows the buffer data so
% the native call receives (<NAME>_ptr, (int)<NAME>_count).
function lines = ngen_variadic_input_lines(VARIABLE, nfixed)
  info = ngen_type_info(VARIABLE.TYPE);
  name = VARIABLE.NAME;
  nf = int2str(nfixed);
  lines = {};
  lines{end + 1} = '';
  lines{end + 1} = ['    // VARIADIC INPUT VARIABLE ', name, ' (varargin)'];
  lines{end + 1} = ['    indexType ', name, '_count = (indexType)argIn.size() - (indexType)', nf, ';'];
  lines{end + 1} = ['    std::vector<', info.c_type, '> ', name, '_buffer((size_t)', name, '_count);'];
  lines{end + 1} = ['    for (indexType ', name, '_k = 0; ', name, '_k < ', name, '_count; ++', name, '_k)'];
  lines{end + 1} = '    {';
  lines{end + 1} = ['        ArrayOf ', name, '_elem = argIn[(indexType)', nf, ' + ', name, '_k];'];
  lines{end + 1} = ['        if (!', name, '_elem.isScalar())'];
  lines{end + 1} = '        {';
  lines{end + 1} = ['            Error(formatI18nMessage(_W("Input argument #%d: scalar expected."), (int)((indexType)', nf, ' + ', name, '_k + 1)));'];
  lines{end + 1} = '        }';
  lines{end + 1} = ['        ', name, '_elem.promoteType(', info.nelson_type, ');'];
  lines{end + 1} = ['        ', name, '_buffer[(size_t)', name, '_k] = *((', info.c_type, '*)', name, '_elem.dataPointer());'];
  lines{end + 1} = '    }';
  lines{end + 1} = ['    ', info.c_type, '* ', name, '_ptr = ', name, '_buffer.data();'];
  lines = lines(:);
end
%=============================================================================
