%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% lines = ngen_language_linkage_note(NGEN_FUNCTION)
%   The generated-source comment that documents the C-linkage binding contract
%   for a 'cpp' or 'rust' native target. Returned as a cellstr of source lines
%   (each a '// ...' comment), or an EMPTY cell for 'c' / 'fortran' so their
%   generated output stays byte-identical. The wrapper binds the native symbol
%   with C linkage (via the extern "C" block), so a C++ target must be declared
%   extern "C" and a Rust target must use #[no_mangle] extern "C"; true C++ name
%   mangling / overloaded symbols are out of scope.
function lines = ngen_language_linkage_note(NGEN_FUNCTION)
  lines = {};
  switch NGEN_FUNCTION.LANGUAGE
    case 'cpp'
      lines = { ...
        '// LANGUAGE = cpp: the native symbol is bound with C linkage. The C++', ...
        '// target must be declared extern "C" (name mangling / overloads are out', ...
        '// of scope; bind an extern "C" entry point instead).' };
    case 'rust'
      lines = { ...
        '// LANGUAGE = rust: the native symbol is bound with C linkage. The Rust', ...
        '// target must be exported with #[no_mangle] extern "C".' };
  end
  lines = lines(:);
end
%=============================================================================
