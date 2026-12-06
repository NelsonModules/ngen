%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% lines = ngen_namevalue_normalization_lines(NGEN_FUNCTION, NFIXED)
%   Emit the NAME-VALUE OPTIONS normalization block of the generated builtin:
%   declare each option's native scratch value (initialized to its DEFAULT),
%   then walk the trailing 'Name', value pairs (from index NFIXED onward),
%   matching each option name, promoting / type-checking its scalar value into
%   the scratch value, and running its optional VALIDATOR. Every option exposes
%   the SAME native handles a fixed scalar input would (<name>_ptr, and for a
%   char option a <name>_string), so the call / extern-declaration emitters treat
%   an option exactly like an ordinary scalar input with no special case.
%
%   Scope: a scalar numeric / logical / char TYPE with a DEFAULT. An unknown name
%   or an odd trailing count is an Error. The block is empty (and the whole
%   generated file byte-identical) when the function declares no NAMEVALUE option.
function lines = ngen_namevalue_normalization_lines(NGEN_FUNCTION, NFIXED)
  V = ngen_namevalue_variables(NGEN_FUNCTION);
  lines = {};
  if isempty(V)
    return
  end
  nf = int2str(NFIXED);
  lines{end + 1} = '    // NAME-VALUE OPTIONS';
  lines{end + 1} = '    // option defaults';
  for k = V(:)'
    info = ngen_type_info(k.TYPE);
    if info.is_char
      lines{end + 1} = ['    std::string ', k.NAME, '_string = ', ngen_namevalue_default(k), ';'];
    else
      lines{end + 1} = ['    ', info.c_type, ' ', k.NAME, '_value = ', ngen_namevalue_default(k), ';'];
    end
  end
  lines{end + 1} = ['    // collect the trailing ''Name'', value pairs (after the ', nf, ' fixed input(s))'];
  lines{end + 1} = ['    if (((indexType)argIn.size() - (indexType)', nf, ') % 2 != 0)'];
  lines{end + 1} = '    {';
  lines{end + 1} = '        Error(_W("Name-value options must be supplied as name/value pairs."));';
  lines{end + 1} = '    }';
  lines{end + 1} = ['    for (indexType nv_k = (indexType)', nf, '; nv_k + 1 < (indexType)argIn.size(); nv_k += 2)'];
  lines{end + 1} = '    {';
  lines{end + 1} = '        std::string nv_name = argIn[nv_k].asUtf8String();';
  first = true;
  for k = V(:)'
    info = ngen_type_info(k.TYPE);
    if first
      lines{end + 1} = ['        if (nv_name == "', k.NAME, '")'];
      first = false;
    else
      lines{end + 1} = ['        else if (nv_name == "', k.NAME, '")'];
    end
    lines{end + 1} = '        {';
    if info.is_char
      lines{end + 1} = ['            ', k.NAME, '_string = argIn[nv_k + 1].asUtf8String();'];
      lines = [lines, ngen_namevalue_validator_lines(k, [k.NAME, '_string'], '            ')];
    else
      lines{end + 1} = '            ArrayOf nv_val = argIn[nv_k + 1];';
      lines{end + 1} = '            if (!nv_val.isScalar())';
      lines{end + 1} = '            {';
      lines{end + 1} = ['                Error(_W("Name-value option ''', k.NAME, ''': a scalar value is expected."));'];
      lines{end + 1} = '            }';
      lines{end + 1} = ['            nv_val.promoteType(', info.nelson_type, ');'];
      lines{end + 1} = ['            ', k.NAME, '_value = *((', info.c_type, '*)nv_val.dataPointer());'];
      lines = [lines, ngen_namevalue_validator_lines(k, [k.NAME, '_value'], '            ')];
    end
    lines{end + 1} = '        }';
  end
  lines{end + 1} = '        else';
  lines{end + 1} = '        {';
  % Option names are ASCII identifiers, so a begin/end widening feeds the wide
  % message template a std::wstring argument (no encoding dependency).
  lines{end + 1} = '            Error(formatI18nMessage(_W("Unknown name-value option: %s."), std::wstring(nv_name.begin(), nv_name.end())));';
  lines{end + 1} = '        }';
  lines{end + 1} = '    }';
  % Expose the SAME native handles a fixed scalar input would, so the call and
  % extern-declaration emitters need no name-value special case.
  for k = V(:)'
    info = ngen_type_info(k.TYPE);
    if info.is_char
      lines{end + 1} = ['    const char* ', k.NAME, '_ptr = ', k.NAME, '_string.c_str();'];
    else
      lines{end + 1} = ['    ', info.c_type, '* ', k.NAME, '_ptr = &', k.NAME, '_value;'];
    end
  end
  lines = lines(:);
end
%=============================================================================
% The DEFAULT expression of a NAME-VALUE option, verbatim (a C literal such as
% '1.0', '10', 'true' or a C string literal '"auto"' for a char option).
function d = ngen_namevalue_default(VARIABLE)
  d = '';
  if isfield(VARIABLE, 'DEFAULT') && ~isempty(VARIABLE.DEFAULT)
    if isnumeric(VARIABLE.DEFAULT)
      d = ngen_num_to_c(VARIABLE.DEFAULT);
    else
      d = char(VARIABLE.DEFAULT);
    end
  end
end
%=============================================================================
% Optional VALIDATOR: a C++ boolean expression using '$' as a placeholder for the
% option's value identifier. When the expression is false, an Error is raised.
% Empty (no VALIDATOR field) emits nothing.
function lines = ngen_namevalue_validator_lines(VARIABLE, valueId, indent)
  lines = {};
  if ~isfield(VARIABLE, 'VALIDATOR') || isempty(VARIABLE.VALIDATOR)
    return
  end
  expr = strrep(char(VARIABLE.VALIDATOR), '$', valueId);
  lines{end + 1} = [indent, 'if (!(', expr, '))'];
  lines{end + 1} = [indent, '{'];
  lines{end + 1} = [indent, '    Error(_W("Name-value option ''', VARIABLE.NAME, ''': validation failed."));'];
  lines{end + 1} = [indent, '}'];
end
%=============================================================================
