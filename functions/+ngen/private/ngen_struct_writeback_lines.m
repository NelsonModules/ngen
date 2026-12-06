%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% lines = ngen_struct_writeback_lines(NAME, S)
%   Emit the field-by-field WRITE-BACK path for a transparent-struct output (or
%   in_out) VARIABLE named NAME with normalized record descriptor S. Assumes the
%   C record '<NAME>_cstruct' has been filled by the native call, and builds the
%   returned Nelson scalar struct '<NAME>_output' from its fields (declaration
%   order preserved): a scalar field through its scalar constructor, a fixed-size
%   array field as an N-element Nelson row vector, and a nested record field as a
%   nested Nelson scalar struct (recursively). Returned as a column cellstr.
function lines = ngen_struct_writeback_lines(NAME, S)
  lines = ngen_struct_writeback_build([NAME, '_cstruct'], NAME, [NAME, '_output'], S);
  lines = lines(:);
end
%=============================================================================
% Build the Nelson scalar struct OUTNAME from the C record expression CEXPR of
% record S. TEMPPREFIX seeds the per-record fieldnames / fieldvalues vectors and
% any nested temporaries. The two-pass shape (all field names pushed, then all
% field values pushed) keeps a flat all-scalar record byte-identical. Returns a
% ROW cellstr.
function lines = ngen_struct_writeback_build(cExpr, tempPrefix, outName, S)
  lines = {};
  lines{end + 1} = ['    stringVector ', tempPrefix, '_fieldnames;'];
  for f = S.FIELDS(:)'
    lines{end + 1} = ['    ', tempPrefix, '_fieldnames.push_back("', f.NAME, '");']; %#ok<AGROW>
  end
  lines{end + 1} = ['    ArrayOfVector ', tempPrefix, '_fieldvalues;'];
  for f = S.FIELDS(:)'
    switch f.FKIND
      case 'scalar'
        lines{end + 1} = ['    ', tempPrefix, '_fieldvalues.push_back(ArrayOf::', f.CTOR, '(', cExpr, '.', f.NAME, '));']; %#ok<AGROW>
      case 'array'
        lines = [lines, ngen_struct_writeback_array_field(cExpr, tempPrefix, f)]; %#ok<AGROW>
      case 'record'
        subExpr = [cExpr, '.', f.NAME];
        subPrefix = [tempPrefix, '_', f.NAME];
        subOut = [subPrefix, '_output'];
        lines = [lines, ngen_struct_writeback_build(subExpr, subPrefix, subOut, f.RECORD)]; %#ok<AGROW>
        lines{end + 1} = ['    ', tempPrefix, '_fieldvalues.push_back(', subOut, ');']; %#ok<AGROW>
    end
  end
  lines{end + 1} = ['    ArrayOf ', outName, ' = ArrayOf::structScalar(', tempPrefix, '_fieldnames, ', tempPrefix, '_fieldvalues);'];
end
%=============================================================================
% Write back a fixed-size scalar array field as a 1-by-N Nelson row vector: an
% owning buffer of the element class, filled from the C array, wrapped as ArrayOf.
% Returns a ROW cellstr.
function lines = ngen_struct_writeback_array_field(cExpr, tempPrefix, f)
  N = int2str(f.LENGTH);
  ptrVar = [tempPrefix, '_', f.NAME, '_ptr'];
  valVar = [tempPrefix, '_', f.NAME, '_value'];
  lines = {};
  lines{end + 1} = ['    ', f.CTYPE, ' *', ptrVar, ' = (', f.CTYPE, '*)ArrayOf::allocateArrayOf(', f.NELSON_TYPE, ', (indexType)', N, ', stringVector(), false);'];
  lines{end + 1} = ['    std::copy(', cExpr, '.', f.NAME, ', ', cExpr, '.', f.NAME, ' + ', N, ', ', ptrVar, ');'];
  lines{end + 1} = ['    ArrayOf ', valVar, '(', f.NELSON_TYPE, ', Dimensions((indexType)1, (indexType)', N, '), (void*)', ptrVar, ');'];
  lines{end + 1} = ['    ', tempPrefix, '_fieldvalues.push_back(', valVar, ');'];
end
%=============================================================================
