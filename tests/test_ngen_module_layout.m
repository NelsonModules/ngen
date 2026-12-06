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
NGEN_FUNCTIONS = struct([]);

NGEN_FUNCTIONS(1).NELSON_NAME = 'example_nig_count';
NGEN_FUNCTIONS(1).NELSON_NAMESPACE = 'Example';
NGEN_FUNCTIONS(1).MODULE_NAME = 'example_module';
NGEN_FUNCTIONS(1).SYMBOL = 'c_count';
NGEN_FUNCTIONS(1).LANGUAGE = 'c';
NGEN_FUNCTIONS(1).VARIABLES = struct([]);

IDX = length(NGEN_FUNCTIONS(1).VARIABLES) + 1;
NGEN_FUNCTIONS(1).VARIABLES(IDX).NAME = 'TXT';
NGEN_FUNCTIONS(1).VARIABLES(IDX).TYPE = 'character';
NGEN_FUNCTIONS(1).VARIABLES(IDX).MODE = 'input';

IDX = length(NGEN_FUNCTIONS(1).VARIABLES) + 1;
NGEN_FUNCTIONS(1).VARIABLES(IDX).NAME = 'COUNT';
NGEN_FUNCTIONS(1).VARIABLES(IDX).TYPE = 'integer';
NGEN_FUNCTIONS(1).VARIABLES(IDX).MODE = 'output';

NGEN_FUNCTIONS(2).NELSON_NAME = 'example_nig_norm';
NGEN_FUNCTIONS(2).NELSON_NAMESPACE = '';
NGEN_FUNCTIONS(2).MODULE_NAME = 'example_module';
NGEN_FUNCTIONS(2).SYMBOL = 'dnorm';
NGEN_FUNCTIONS(2).LANGUAGE = 'fortran';
NGEN_FUNCTIONS(2).VARIABLES = struct([]);

IDX = length(NGEN_FUNCTIONS(2).VARIABLES) + 1;
NGEN_FUNCTIONS(2).VARIABLES(IDX).NAME = 'A';
NGEN_FUNCTIONS(2).VARIABLES(IDX).TYPE = 'double_array';
NGEN_FUNCTIONS(2).VARIABLES(IDX).MODE = 'input';
NGEN_FUNCTIONS(2).VARIABLES(IDX).DIMENSION_M = 2;
NGEN_FUNCTIONS(2).VARIABLES(IDX).DIMENSION_N = 2;

IDX = length(NGEN_FUNCTIONS(2).VARIABLES) + 1;
NGEN_FUNCTIONS(2).VARIABLES(IDX).NAME = 'R';
NGEN_FUNCTIONS(2).VARIABLES(IDX).TYPE = 'double';
NGEN_FUNCTIONS(2).VARIABLES(IDX).MODE = 'output';

dir_dest = [tempdir(), 'test_ngen_', createGUID()];
try
  mkdir(dir_dest);
  mkdir([dir_dest, '/builtin']);
  mkdir([dir_dest, '/builtin/cpp']);
  mkdir([dir_dest, '/builtin/include']);

  ngen.gateway(NGEN_FUNCTIONS, dir_dest);

  asserts.istrue(isfile([dir_dest, '/builtin/cpp/Gateway.cpp']));
  asserts.istrue(isfile([dir_dest, '/builtin/cpp/example_nig_countBuiltin.cpp']));
  asserts.istrue(isfile([dir_dest, '/builtin/cpp/example_nig_normBuiltin.cpp']));
  asserts.istrue(isfile([dir_dest, '/builtin/include/example_nig_countBuiltin.hpp']));
  asserts.istrue(isfile([dir_dest, '/builtin/include/example_nig_normBuiltin.hpp']));
  asserts.isfalse(isfile([dir_dest, '/Gateway.cpp']));

  gateway = fileread([dir_dest, '/builtin/cpp/Gateway.cpp']);
  count_cpp = fileread([dir_dest, '/builtin/cpp/example_nig_countBuiltin.cpp']);
  norm_cpp = fileread([dir_dest, '/builtin/cpp/example_nig_normBuiltin.cpp']);
  count_hpp = fileread([dir_dest, '/builtin/include/example_nig_countBuiltin.hpp']);

  asserts.istrue(contains(gateway, 'const std::wstring gatewayName = L"example_module";'));
  asserts.istrue(contains(gateway, '#include "example_nig_countBuiltin.hpp"'));
  asserts.istrue(contains(gateway, '#include "example_nig_normBuiltin.hpp"'));
  asserts.istrue(contains(gateway, '{ "example_nig_count", (ptrBuiltin)Nelson::ExampleGateway::example_nig_countBuiltin, 1, 1, CPP_BUILTIN },'));
  asserts.istrue(contains(gateway, '{ "example_nig_norm", (ptrBuiltin)Nelson::example_nig_normBuiltin, 1, 1, CPP_BUILTIN },'));

  asserts.istrue(contains(count_hpp, 'namespace ExampleGateway'));
  asserts.istrue(contains(count_cpp, 'extern int c_count ( const char *TXT, int *COUNT);'));
  asserts.istrue(contains(count_cpp, 'std::string TXT_string = TXT.asUtf8String();'));
  asserts.istrue(contains(count_cpp, 'retval << COUNT_output;'));
  asserts.istrue(contains(norm_cpp, 'extern int dnorm_ (const double *A, double *R);'));
  asserts.istrue(contains(norm_cpp, 'Dimensions dimsA_expected(2, 2);'));
  asserts.istrue(contains(norm_cpp, 'dnorm_ ( A_ptr, R_output_ptr);'));

  rmdir(dir_dest, 's');
catch ex
  if isdir(dir_dest)
    rmdir(dir_dest, 's');
  end
  rethrow(ex);
end
%=============================================================================
