%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
% <--CHECK REF-->
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
% ngen gateway generation example

NGEN_FUNCTION = struct();
NGEN_FUNCTION.NELSON_NAME = 'example_nig_sum';
NGEN_FUNCTION.NELSON_NAMESPACE = 'Example'; % optional
NGEN_FUNCTION.MODULE_NAME = 'example';
NGEN_FUNCTION.SYMBOL = 'sum';
NGEN_FUNCTION.LANGUAGE = 'fortran';

NGEN_FUNCTION.VARIABLES = struct([]);
IDX = length(NGEN_FUNCTION.VARIABLES) + 1;
NGEN_FUNCTION.VARIABLES(IDX).NAME = 'A';
NGEN_FUNCTION.VARIABLES(IDX).TYPE = 'integer';
NGEN_FUNCTION.VARIABLES(IDX).MODE = 'input';

IDX = length(NGEN_FUNCTION.VARIABLES) + 1;
NGEN_FUNCTION.VARIABLES(IDX).NAME = 'B';
NGEN_FUNCTION.VARIABLES(IDX).TYPE = 'integer';
NGEN_FUNCTION.VARIABLES(IDX).MODE = 'input';

IDX = length(NGEN_FUNCTION.VARIABLES) + 1;
NGEN_FUNCTION.VARIABLES(IDX).NAME = 'OUTPUT';
NGEN_FUNCTION.VARIABLES(IDX).TYPE = 'integer';
NGEN_FUNCTION.VARIABLES(IDX).MODE = 'output';
%=============================================================================
dir_dest = [tempdir(), 'test_ngen'];
if isdir(dir_dest)
  rmdir(dir_dest, 's');
end
mkdir(dir_dest);
%=============================================================================
ngen.gateway(NGEN_FUNCTION, dir_dest);
fileread([dir_dest,'/Gateway.cpp'])
fileread([dir_dest,'/example_nig_sumBuiltin.hpp'])
fileread([dir_dest,'/example_nig_sumBuiltin.cpp'])
%=============================================================================
rmdir(dir_dest, 's');
%=============================================================================
