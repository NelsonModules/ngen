%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
NGEN_FUNCTION = struct();
NGEN_FUNCTION.NELSON_NAME = 'example_nig_mix';
NGEN_FUNCTION.MODULE_NAME = 'example';
NGEN_FUNCTION.SYMBOL = 'mix';
NGEN_FUNCTION.LANGUAGE = 'c';

NGEN_FUNCTION.VARIABLES = struct([]);
IDX = length(NGEN_FUNCTION.VARIABLES) + 1;
NGEN_FUNCTION.VARIABLES(IDX).NAME = 'X';
NGEN_FUNCTION.VARIABLES(IDX).TYPE = 'double_array';
NGEN_FUNCTION.VARIABLES(IDX).MODE = 'input';
NGEN_FUNCTION.VARIABLES(IDX).DIMENSION_M = 2;
NGEN_FUNCTION.VARIABLES(IDX).DIMENSION_N = 3;
NGEN_FUNCTION.VARIABLES(IDX).NO_DIMENSIONS_CHECK = true;

IDX = length(NGEN_FUNCTION.VARIABLES) + 1;
NGEN_FUNCTION.VARIABLES(IDX).NAME = 'STATE';
NGEN_FUNCTION.VARIABLES(IDX).TYPE = 'integer';
NGEN_FUNCTION.VARIABLES(IDX).MODE = 'in_out';

IDX = length(NGEN_FUNCTION.VARIABLES) + 1;
NGEN_FUNCTION.VARIABLES(IDX).NAME = 'WORK';
NGEN_FUNCTION.VARIABLES(IDX).TYPE = 'double';
NGEN_FUNCTION.VARIABLES(IDX).MODE = 'local';
NGEN_FUNCTION.VARIABLES(IDX).VALUE = '42.0';

IDX = length(NGEN_FUNCTION.VARIABLES) + 1;
NGEN_FUNCTION.VARIABLES(IDX).NAME = 'Y';
NGEN_FUNCTION.VARIABLES(IDX).TYPE = 'double_array';
NGEN_FUNCTION.VARIABLES(IDX).MODE = 'output';
NGEN_FUNCTION.VARIABLES(IDX).DIMENSION_M = 2;
NGEN_FUNCTION.VARIABLES(IDX).DIMENSION_N = 3;

dir_dest = [tempdir(), 'test_ngen_', createGUID()];
try
  mkdir(dir_dest);
  ngen.gateway(NGEN_FUNCTION, dir_dest);
  gateway = fileread([dir_dest, '/Gateway.cpp']);
  hpp = fileread([dir_dest, '/example_nig_mixBuiltin.hpp']);
  cpp = fileread([dir_dest, '/example_nig_mixBuiltin.cpp']);

  asserts.istrue(contains(gateway, '(ptrBuiltin)Nelson::example_nig_mixBuiltin'));
  asserts.istrue(contains(gateway, 'CPP_BUILTIN'));
  asserts.istrue(contains(hpp, 'example_nig_mixBuiltin(int nLhs, const ArrayOfVector& argIn);'));
  asserts.isfalse(contains(cpp, 'Evaluator* eval'));
  asserts.istrue(contains(cpp, 'nargoutcheck(nLhs, 0, 2);'));
  asserts.istrue(contains(cpp, 'nargincheck(argIn, 2, 2);'));
  asserts.istrue(contains(cpp, '// DIMENSIONS NOT CHECKED FOR #1 X'));
  asserts.istrue(contains(cpp, 'retval << STATE_output;'));
  asserts.istrue(contains(cpp, 'retval << Y_output;'));
  asserts.istrue(contains(cpp, 'ArrayOf Y_output = ArrayOf::doubleMatrix2d((indexType)2, (indexType)3);'));
  asserts.isfalse(contains(cpp, '% DIMENSIONS NOT CHECKED'));
  rmdir(dir_dest, 's');
catch ex
  if isdir(dir_dest)
    rmdir(dir_dest, 's');
  end
  rethrow(ex);
end
%=============================================================================
