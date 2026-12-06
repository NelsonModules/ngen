%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% lines = ngen_struct_read_lines(NAME, S)
%   Emit the field-by-field READ path for a transparent-struct input (or in_out)
%   VARIABLE named NAME with normalized record descriptor S. Assumes the caller
%   already declared 'ArrayOf NAME = argIn[i];'. Validates that NAME is a scalar
%   struct carrying each field, declares a C record '<NAME>_cstruct' and reads
%   every field into it: a scalar field with its scalar getter, a fixed-size
%   array field element-by-element (validating the Nelson vector length), and a
%   nested record field recursively. Returned as a column cellstr.
function lines = ngen_struct_read_lines(NAME, S)
  lines = {};
  lines{end + 1} = ['    if (!', NAME, '.isStruct() || !', NAME, '.isScalar())'];
  lines{end + 1} = '    {';
  lines{end + 1} = ['        Error(_("Input argument ''', NAME, ''' must be a scalar struct."));'];
  lines{end + 1} = '    }';
  lines{end + 1} = ['    ', S.NAME, ' ', NAME, '_cstruct;'];
  lines = [lines, ngen_struct_read_fields(NAME, [NAME, '_cstruct'], NAME, NAME, S)];
  lines = lines(:);
end
%=============================================================================
% Emit the per-field reads of record S from the Nelson ArrayOf expression AVEXPR
% into the C lvalue CLVALUE. TEMPPREFIX seeds unique C temporary names; DISP is
% the struct spelling used in the (human-readable) error messages. Returns a ROW
% cellstr (the caller keeps everything as a row and transposes once at the top).
function lines = ngen_struct_read_fields(avExpr, cLValue, tempPrefix, disp, S)
  lines = {};
  for f = S.FIELDS(:)'
    fieldVar = [tempPrefix, '_field_', f.NAME];
    lines{end + 1} = ['    if (!', avExpr, '.isField("', f.NAME, '"))']; %#ok<AGROW>
    lines{end + 1} = '    {'; %#ok<AGROW>
    lines{end + 1} = ['        Error(_("Struct ''', disp, ''' is missing field ''', f.NAME, '''."));']; %#ok<AGROW>
    lines{end + 1} = '    }'; %#ok<AGROW>
    lines{end + 1} = ['    ArrayOf ', fieldVar, ' = ', avExpr, '.field("', f.NAME, '");']; %#ok<AGROW>
    switch f.FKIND
      case 'scalar'
        lines{end + 1} = ['    ', cLValue, '.', f.NAME, ' = (', f.CTYPE, ')', fieldVar, '.', f.GETTER, '();']; %#ok<AGROW>
      case 'array'
        lines = [lines, ngen_struct_read_array_field(fieldVar, cLValue, disp, f)]; %#ok<AGROW>
      case 'record'
        lines{end + 1} = ['    if (!', fieldVar, '.isStruct() || !', fieldVar, '.isScalar())']; %#ok<AGROW>
        lines{end + 1} = '    {'; %#ok<AGROW>
        lines{end + 1} = ['        Error(_("Field ''', disp, '.', f.NAME, ''' must be a scalar struct."));']; %#ok<AGROW>
        lines{end + 1} = '    }'; %#ok<AGROW>
        lines = [lines, ngen_struct_read_fields(fieldVar, [cLValue, '.', f.NAME], ...
          fieldVar, [disp, '.', f.NAME], f.RECORD)]; %#ok<AGROW>
    end
  end
end
%=============================================================================
% Read a fixed-size scalar array field: validate the Nelson vector length is N,
% promote it to the element class and copy the N elements into the C array.
% Returns a ROW cellstr.
function lines = ngen_struct_read_array_field(fieldVar, cLValue, disp, f)
  N = int2str(f.LENGTH);
  ptrVar = [fieldVar, '_ptr'];
  lines = {};
  lines{end + 1} = ['    if ((int)', fieldVar, '.elementCount() != ', N, ')'];
  lines{end + 1} = '    {';
  lines{end + 1} = ['        Error(_("Field ''', disp, '.', f.NAME, ''' must have ', N, ' elements."));'];
  lines{end + 1} = '    }';
  lines{end + 1} = ['    ', fieldVar, '.promoteType(', f.NELSON_TYPE, ');'];
  lines{end + 1} = ['    const ', f.CTYPE, ' *', ptrVar, ' = (const ', f.CTYPE, '*)', fieldVar, '.dataPointer();'];
  lines{end + 1} = ['    std::copy(', ptrVar, ', ', ptrVar, ' + ', N, ', ', cLValue, '.', f.NAME, ');'];
end
%=============================================================================
