%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Generate C++ builtin + gateway sources from a struct description of functions.
%
% ngen.gateway is the core code generator. You describe the native functions to
% expose as a struct array (name, module, symbol, language and a list of typed
% variables), and it writes the <name>Builtin.cpp / <name>Builtin.hpp wrappers
% plus the Gateway.cpp that registers them with Nelson. No toolchain is needed
% to GENERATE the sources (only to compile them later).
%=============================================================================
if ~ismodule('ngen')
  run([fileparts(mfilename('fullpathext')), '/../loader.m']);
end
%=============================================================================
disp('=== ngen demo: gateway code generation ===');

% A throwaway destination directory.
dest = [tempdir(), createGUID()];
mkdir(dest);

% Describe a native function 'demo_sum(int32 A, int32 B) -> int32 OUTPUT'.
% VARIABLES is a struct array; each entry has a NAME, a Nelson TYPE and a MODE
% ('input' | 'output' | 'in_out' | 'local').
F = struct();
F.NELSON_NAME = 'demo_sum';         % the Nelson function name
F.NELSON_NAMESPACE = 'Demo';        % optional C++ namespace
F.MODULE_NAME = 'demo';             % owning module
F.SYMBOL = 'demo_sum';              % native symbol to call
F.LANGUAGE = 'c';                   % 'c' | 'fortran' | 'cpp' | 'rust'
F.CALLING = 'byval';                % ordinary C: scalars by value, return captured
F.VARIABLES = struct([]);
F.VARIABLES(1).NAME = 'A';      F.VARIABLES(1).TYPE = 'int32'; F.VARIABLES(1).MODE = 'input';
F.VARIABLES(2).NAME = 'B';      F.VARIABLES(2).TYPE = 'int32'; F.VARIABLES(2).MODE = 'input';
F.VARIABLES(3).NAME = 'OUTPUT'; F.VARIABLES(3).TYPE = 'int32'; F.VARIABLES(3).MODE = 'output';

% A second function taking a double array input and returning its scaled copy.
G = struct();
G.NELSON_NAME = 'demo_scale';
G.NELSON_NAMESPACE = 'Demo';
G.MODULE_NAME = 'demo';
G.SYMBOL = 'demo_scale';
G.LANGUAGE = 'c';
G.CALLING = 'byval';
G.VARIABLES = struct([]);
G.VARIABLES(1).NAME = 'X';      G.VARIABLES(1).TYPE = 'double_array'; G.VARIABLES(1).MODE = 'input';
G.VARIABLES(2).NAME = 'FACTOR'; G.VARIABLES(2).TYPE = 'double';       G.VARIABLES(2).MODE = 'input';
G.VARIABLES(3).NAME = 'Y';      G.VARIABLES(3).TYPE = 'double_array'; G.VARIABLES(3).MODE = 'output';
G.VARIABLES(3).DIMENSION_M = 'X.getRows()';    % result shape follows the input
G.VARIABLES(3).DIMENSION_N = 'X.getColumns()';

FUNCTIONS = [F, G];

% Generate the sources.
ngen.gateway(FUNCTIONS, dest);

% Show the interesting output: the generated Gateway.cpp registers both builtins.
disp('--- Generated Gateway.cpp ---');
disp(fileread([dest, '/Gateway.cpp']));

disp('--- Generated demo_sumBuiltin.cpp ---');
disp(fileread([dest, '/demo_sumBuiltin.cpp']));

% Clean up.
rmdir(dest, 's');
disp('=== demo done ===');
%=============================================================================
