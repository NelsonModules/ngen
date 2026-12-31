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
addpath([fileparts(mfilename('fullpathext')), '/helpers']);
NGEN_FUNCTION = struct();
NGEN_FUNCTION.NELSON_NAME = 'example_nig_sum';
NGEN_FUNCTION.MODULE_NAME = 'example';
NGEN_FUNCTION.SYMBOL = 'sum';
NGEN_FUNCTION.LANGUAGE = 'fortran';

NGEN_FUNCTION.VARIABLES = struct([]);
IDX = length(NGEN_FUNCTION.VARIABLES) + 1;
NGEN_FUNCTION.VARIABLES(IDX).NAME = 'A';
NGEN_FUNCTION.VARIABLES(IDX).TYPE = 'integer';
NGEN_FUNCTION.VARIABLES(IDX).MODE = 'input';

IDX = length(NGEN_FUNCTION.VARIABLES) + 1;
NGEN_FUNCTION.VARIABLES(IDX).NAME = 'OUTPUT';
NGEN_FUNCTION.VARIABLES(IDX).TYPE = 'integer';
NGEN_FUNCTION.VARIABLES(IDX).MODE = 'output';

dir_dest = [tempdir(), 'test_ngen_', createGUID()];
try
  mkdir(dir_dest);

  INVALID_FUNCTION = NGEN_FUNCTION;
  INVALID_FUNCTION = rmfield(INVALID_FUNCTION, 'MODULE_NAME');
  ngen_assert_error_id('ngen.gateway(INVALID_FUNCTION, dir_dest)', ...
    'ngen:invalidFunctionDefinition');

  INVALID_FUNCTION = NGEN_FUNCTION;
  INVALID_FUNCTION.NELSON_NAMESPACE = '1bad';
  ngen_assert_error_id('ngen.gateway(INVALID_FUNCTION, dir_dest)', ...
    'ngen:invalidFunctionDefinition');

  % 'c', 'fortran', 'cpp' and 'rust' are supported languages; an unknown one is
  % still rejected.
  INVALID_FUNCTION = NGEN_FUNCTION;
  INVALID_FUNCTION.LANGUAGE = 'pascal';
  ngen_assert_error_id('ngen.gateway(INVALID_FUNCTION, dir_dest)', ...
    'ngen:invalidFunctionDefinition');

  INVALID_FUNCTION = NGEN_FUNCTION;
  INVALID_FUNCTION.NELSON_NAME = '1bad';
  ngen_assert_error_id('ngen.gateway(INVALID_FUNCTION, dir_dest)', ...
    'ngen:invalidFunctionDefinition');

  INVALID_FUNCTION = NGEN_FUNCTION;
  INVALID_FUNCTION.VARIABLES(1).TYPE = 'not_a_real_type';
  ngen_assert_error_id('ngen.gateway(INVALID_FUNCTION, dir_dest)', ...
    'ngen:invalidFunctionDefinition');

  INVALID_FUNCTION = NGEN_FUNCTION;
  IDX = length(INVALID_FUNCTION.VARIABLES) + 1;
  INVALID_FUNCTION.VARIABLES(IDX).NAME = 'TXT';
  INVALID_FUNCTION.VARIABLES(IDX).TYPE = 'character';
  INVALID_FUNCTION.VARIABLES(IDX).MODE = 'output';
  ngen_assert_error_id('ngen.gateway(INVALID_FUNCTION, dir_dest)', ...
    'ngen:invalidFunctionDefinition');

  INVALID_FUNCTION = NGEN_FUNCTION;
  IDX = length(INVALID_FUNCTION.VARIABLES) + 1;
  INVALID_FUNCTION.VARIABLES(IDX).NAME = 'TXT';
  INVALID_FUNCTION.VARIABLES(IDX).TYPE = 'character';
  INVALID_FUNCTION.VARIABLES(IDX).MODE = 'local';
  ngen_assert_error_id('ngen.gateway(INVALID_FUNCTION, dir_dest)', ...
    'ngen:invalidFunctionDefinition');

  INVALID_FUNCTION = NGEN_FUNCTION;
  IDX = length(INVALID_FUNCTION.VARIABLES) + 1;
  INVALID_FUNCTION.VARIABLES(IDX).NAME = 'B';
  INVALID_FUNCTION.VARIABLES(IDX).TYPE = 'double_array';
  INVALID_FUNCTION.VARIABLES(IDX).MODE = 'output';
  ngen_assert_error_id('ngen.gateway(INVALID_FUNCTION, dir_dest)', ...
    'ngen:invalidFunctionDefinition');

  rmdir(dir_dest, 's');
catch ex
  if isdir(dir_dest)
    rmdir(dir_dest, 's');
  end
  rethrow(ex);
end
%=============================================================================
