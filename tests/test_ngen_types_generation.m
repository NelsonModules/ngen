%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Phase 2 type expansion: assert the table-driven emitters produce the correct
% promoteType(NLS_X), (c_type*) casts and output factory/allocate for each of
% the newly supported scalar and array types (waves a and b).
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
% type -> {NLS enum, C spelling, scalar RowVector factory, Matrix2d factory}
% An empty factory means the class has no count-based factory and the generator
% falls back to allocateArrayOf(...) + owning ArrayOf(...).
cases = { ...
  'logical', 'NLS_LOGICAL', 'logical',              '',                '';               ...
  'single',  'NLS_SINGLE',  'single',               'singleRowVector', 'singleMatrix2d'; ...
  'int8',    'NLS_INT8',    'int8',                 'int8RowVector',   'int8Matrix2d';   ...
  'int16',   'NLS_INT16',   'int16',                'int16RowVector',  'int16Matrix2d';  ...
  'int32',   'NLS_INT32',   'int32',                'int32RowVector',  'int32Matrix2d';  ...
  'int64',   'NLS_INT64',   'int64',                'int64RowVector',  'int64Matrix2d';  ...
  'uint8',   'NLS_UINT8',   'uint8',                'uint8RowVector',  'uint8Matrix2d';  ...
  'uint16',  'NLS_UINT16',  'uint16',               'uint16RowVector', 'uint16Matrix2d'; ...
  'uint32',  'NLS_UINT32',  'uint32',               'uint32RowVector', 'uint32Matrix2d'; ...
  'uint64',  'NLS_UINT64',  'uint64',               'uint64RowVector', 'uint64Matrix2d'; ...
  'dcomplex','NLS_DCOMPLEX','std::complex<double>', '',                '';               ...
  'scomplex','NLS_SCOMPLEX','std::complex<float>',  '',                ''};

for row = 1:size(cases, 1)
  type = cases{row, 1};
  nls  = cases{row, 2};
  ctyp = cases{row, 3};
  rowf = cases{row, 4};
  matf = cases{row, 5};

  % ------------------------------------------------------------------ scalar
  F = struct();
  F.NELSON_NAME = ['tt_', type];
  F.NELSON_NAMESPACE = 'Tt';
  F.MODULE_NAME = 'tt';
  F.SYMBOL = ['tt_', type];
  F.LANGUAGE = 'c';
  F.VARIABLES = struct([]);
  F.VARIABLES(1).NAME = 'A'; F.VARIABLES(1).TYPE = type; F.VARIABLES(1).MODE = 'input';
  F.VARIABLES(2).NAME = 'R'; F.VARIABLES(2).TYPE = type; F.VARIABLES(2).MODE = 'output';

  dir_dest = [tempdir(), 'test_ngen_types_', createGUID()];
  try
    mkdir(dir_dest);
    ngen.gateway(F, dir_dest);
    cpp = fileread([dir_dest, '/tt_', type, 'Builtin.cpp']);

    % signature: scalar input pointer of the right C type.
    assert_istrue(contains(cpp, [' ', ctyp, ' *A']));
    % read path.
    assert_istrue(contains(cpp, ['A.promoteType(', nls, ');']));
    assert_istrue(contains(cpp, [ctyp, ' *A_ptr = (', ctyp, '*)A.dataPointer();']));
    % output construction.
    if isempty(rowf)
      assert_istrue(contains(cpp, [ctyp, ' *R_output_ptr = (', ctyp, '*)ArrayOf::allocateArrayOf(', nls, ',']));
      assert_istrue(contains(cpp, ['ArrayOf R_output(', nls, ', Dimensions']));
    else
      assert_istrue(contains(cpp, ['ArrayOf R_output = ArrayOf::', rowf, '(1);']));
      assert_istrue(contains(cpp, [ctyp, ' *R_output_ptr = (', ctyp, '*)R_output.dataPointer();']));
    end
    % complex types must pull in <complex>.
    if contains(ctyp, 'std::complex')
      assert_istrue(contains(cpp, '#include <complex>'));
    end
    rmdir(dir_dest, 's');
  catch ex
    if isdir(dir_dest), rmdir(dir_dest, 's'); end
    rethrow(ex);
  end

  % ------------------------------------------------------------------- array
  F = struct();
  F.NELSON_NAME = ['ta_', type];
  F.NELSON_NAMESPACE = 'Ta';
  F.MODULE_NAME = 'ta';
  F.SYMBOL = ['ta_', type];
  F.LANGUAGE = 'c';
  F.VARIABLES = struct([]);
  F.VARIABLES(1).NAME = 'A'; F.VARIABLES(1).TYPE = [type, '_array']; F.VARIABLES(1).MODE = 'input';
  F.VARIABLES(1).DIMENSION_M = 2; F.VARIABLES(1).DIMENSION_N = 3; F.VARIABLES(1).NO_DIMENSIONS_CHECK = true;
  F.VARIABLES(2).NAME = 'R'; F.VARIABLES(2).TYPE = [type, '_array']; F.VARIABLES(2).MODE = 'output';
  F.VARIABLES(2).DIMENSION_M = 2; F.VARIABLES(2).DIMENSION_N = 3;

  dir_dest = [tempdir(), 'test_ngen_types_', createGUID()];
  try
    mkdir(dir_dest);
    ngen.gateway(F, dir_dest);
    cpp = fileread([dir_dest, '/ta_', type, 'Builtin.cpp']);

    % array input: const pointer.
    assert_istrue(contains(cpp, ['const ', ctyp, ' *A']));
    assert_istrue(contains(cpp, ['A.promoteType(', nls, ');']));
    assert_istrue(contains(cpp, [ctyp, ' *A_ptr = (', ctyp, '*)A.dataPointer();']));
    % array output construction.
    if isempty(matf)
      assert_istrue(contains(cpp, [ctyp, ' *R_output_ptr = (', ctyp, '*)ArrayOf::allocateArrayOf(', nls, ',']));
      assert_istrue(contains(cpp, ['ArrayOf R_output(', nls, ', Dimensions((indexType)2, (indexType)3)']));
    else
      assert_istrue(contains(cpp, ['ArrayOf R_output = ArrayOf::', matf, '((indexType)2, (indexType)3);']));
      assert_istrue(contains(cpp, [ctyp, ' *R_output_ptr = (', ctyp, '*)R_output.dataPointer();']));
    end
    rmdir(dir_dest, 's');
  catch ex
    if isdir(dir_dest), rmdir(dir_dest, 's'); end
    rethrow(ex);
  end
end
%=============================================================================
% Back-compat: 'integer' / 'integer_array' remain accepted as int32 aliases and
% still emit the historical 'int' C spelling (not 'int32').
F = struct();
F.NELSON_NAME = 'tt_integer';
F.MODULE_NAME = 'tt';
F.SYMBOL = 'tt_integer';
F.LANGUAGE = 'c';
F.VARIABLES = struct([]);
F.VARIABLES(1).NAME = 'A'; F.VARIABLES(1).TYPE = 'integer'; F.VARIABLES(1).MODE = 'input';
F.VARIABLES(2).NAME = 'R'; F.VARIABLES(2).TYPE = 'integer'; F.VARIABLES(2).MODE = 'output';
dir_dest = [tempdir(), 'test_ngen_types_', createGUID()];
try
  mkdir(dir_dest);
  ngen.gateway(F, dir_dest);
  cpp = fileread([dir_dest, '/tt_integerBuiltin.cpp']);
  assert_istrue(contains(cpp, 'A.promoteType(NLS_INT32);'));
  assert_istrue(contains(cpp, 'int *A_ptr = (int*)A.dataPointer();'));
  assert_istrue(contains(cpp, 'ArrayOf R_output = ArrayOf::int32RowVector(1);'));
  assert_isfalse(contains(cpp, 'int32 *A_ptr'));
  rmdir(dir_dest, 's');
catch ex
  if isdir(dir_dest), rmdir(dir_dest, 's'); end
  rethrow(ex);
end
%=============================================================================
