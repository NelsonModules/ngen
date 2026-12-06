%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% C++ / Rust symbol linkage (roadmap Phase 3.9). LANGUAGE 'cpp' and 'rust' bind
% through the SAME extern "C" (C-linkage) path as 'c': the native symbol must be
% declared extern "C" (C++) or #[no_mangle] extern "C" (Rust). True C++ name
% mangling / overloads are out of scope. 'c' / 'fortran' output is unchanged.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
LF = char(10);

cppTxt = ngen_ll_gen(ngen_ll_desc('cpp'));
rustTxt = ngen_ll_gen(ngen_ll_desc('rust'));
cTxt = ngen_ll_gen(ngen_ll_desc('c'));
fortranTxt = ngen_ll_gen(ngen_ll_desc('fortran'));

% --------------------------------------------------------------------- cpp
% C-linkage extern block, a plain (unmangled) symbol, and the cpp linkage note.
assert_istrue(contains(cppTxt, 'extern "C"'));
assert_istrue(contains(cppTxt, 'extern int llsym ('));   % plain symbol, no mangling, no '_'
assert_isfalse(contains(cppTxt, 'llsym_ ('));            % NOT the Fortran underscore form
assert_istrue(contains(cppTxt, 'LANGUAGE = cpp'));

% --------------------------------------------------------------------- rust
assert_istrue(contains(rustTxt, 'extern "C"'));
assert_istrue(contains(rustTxt, 'extern int llsym ('));
assert_istrue(contains(rustTxt, '#[no_mangle] extern "C"'));
assert_isfalse(contains(rustTxt, 'llsym_ ('));

% ------------------------------------------------------------ c: unchanged
% No language note is emitted for 'c'; the extern uses the plain symbol.
assert_isfalse(contains(cTxt, 'LANGUAGE ='));
assert_istrue(contains(cTxt, 'extern int llsym ('));

% Byte-identity proof: the ONLY difference between cpp and c is the inserted
% 3-line linkage note. Removing it from the cpp output reproduces the c output.
cppNote = ['// LANGUAGE = cpp: the native symbol is bound with C linkage. The C++', LF, ...
  '// target must be declared extern "C" (name mangling / overloads are out', LF, ...
  '// of scope; bind an extern "C" entry point instead).', LF];
assert_isequal(strrep(cppTxt, cppNote, ''), cTxt);

rustNote = ['// LANGUAGE = rust: the native symbol is bound with C linkage. The Rust', LF, ...
  '// target must be exported with #[no_mangle] extern "C".', LF];
assert_isequal(strrep(rustTxt, rustNote, ''), cTxt);

% ------------------------------------------------------ fortran: unchanged
% The historical Fortran ABI: trailing-underscore symbol, no language note.
assert_isfalse(contains(fortranTxt, 'LANGUAGE ='));
assert_istrue(contains(fortranTxt, 'extern int llsym_ ('));

% ------------------------------------------------------ an invalid language
ok = false;
try
  ngen_ll_gen(ngen_ll_desc('pascal'));
catch e
  ok = startsWith(e.identifier, 'ngen:invalidFunctionDefinition');
end
assert_istrue(ok);
%=============================================================================
function F = ngen_ll_desc(lang)
  % Same descriptor shape for every language so the outputs can be compared.
  F = struct();
  F.NELSON_NAME = 'll_fun';
  F.NELSON_NAMESPACE = 'Ll';
  F.MODULE_NAME = 'll';
  F.SYMBOL = 'llsym';
  F.LANGUAGE = lang;
  F.VARIABLES = struct([]);
  F.VARIABLES(1).NAME = 'A'; F.VARIABLES(1).TYPE = 'double'; F.VARIABLES(1).MODE = 'input';
  F.VARIABLES(2).NAME = 'R'; F.VARIABLES(2).TYPE = 'double'; F.VARIABLES(2).MODE = 'output';
end
%=============================================================================
function cpp = ngen_ll_gen(F)
  d = [tempdir(), 'test_ngen_ll_', createGUID()];
  mkdir(d);
  ngen.gateway(F, d);
  cpp = fileread([d, '/ll_funBuiltin.cpp']);
  rmdir(d, 's');
end
%=============================================================================
