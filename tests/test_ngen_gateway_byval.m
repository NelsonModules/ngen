%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% The per-function CALLING descriptor selects the native ABI ngen.gateway emits:
%   - 'byref' (default, absent): every scalar is marshalled BY REFERENCE (the
%     historical Fortran/SLICOT ABI); the native return is ignored and the
%     synthesized scalar output is an extra result-pointer argument.
%   - 'byval': the ordinary C ABI; scalar inputs are passed BY VALUE, arrays keep
%     their pointer, and the native RETURN VALUE is captured into the synthesized
%     scalar output (no result-pointer argument).
% Assert both shapes on the same descriptor, that the default is byref, and that
% an invalid CALLING value is rejected with a public ngen:* identifier.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
dest = strrep([tempdir(), 'ngen_byval_', createGUID()], '\', '/');
try
  mkdir(dest);

  % A clean scalar function: int add(int a, int b) returning int.
  F = struct();
  F.NELSON_NAME = 'add';
  F.NELSON_NAMESPACE = '';
  F.MODULE_NAME = 'demo';
  F.SYMBOL = 'add';
  F.LANGUAGE = 'c';
  F.VARIABLES = struct([]);
  F.VARIABLES(1).NAME = 'a'; F.VARIABLES(1).TYPE = 'int32'; F.VARIABLES(1).MODE = 'input';
  F.VARIABLES(2).NAME = 'b'; F.VARIABLES(2).TYPE = 'int32'; F.VARIABLES(2).MODE = 'input';
  F.VARIABLES(3).NAME = 'add_result'; F.VARIABLES(3).TYPE = 'int32'; F.VARIABLES(3).MODE = 'output';

  % --- (1) byval: scalars by value + captured return, no result-pointer arg. --
  Fv = F; Fv.CALLING = 'byval';
  ngen.gateway(Fv, dest);
  cpp = fileread([dest, '/addBuiltin.cpp']);
  % Real return type in the extern declaration (not the fixed 'int').
  assert_istrue(contains(cpp, 'extern int32 add ('));
  % The native call passes scalar inputs BY VALUE (dereferenced) and captures
  % the native return value into the synthesized scalar output; no result
  % pointer is passed.
  assert_istrue(contains(cpp, 'add_result_output_ptr[0] = add ( *a_ptr, *b_ptr);'));
  % No result-pointer argument is passed to the native symbol.
  assert_isfalse(contains(cpp, ', add_result_output_ptr);'));
  delete([dest, '/addBuiltin.cpp']);

  % --- (2) byref (default, CALLING absent): the historical by-reference shape. -
  ngen.gateway(F, dest);
  cppRef = fileread([dest, '/addBuiltin.cpp']);
  % Fixed 'int' return type; the native return is ignored.
  assert_istrue(contains(cppRef, 'extern int add ('));
  % Every argument (inputs and the result) is a pointer.
  assert_istrue(contains(cppRef, 'add ( a_ptr, b_ptr, add_result_output_ptr);'));
  % No by-value dereference in the call and no return capture.
  assert_isfalse(contains(cppRef, 'add ( *a_ptr'));
  assert_isfalse(contains(cppRef, 'add_result_output_ptr[0] = add ('));

  % --- (3) An explicit CALLING = 'byref' matches the default byref output. -----
  delete([dest, '/addBuiltin.cpp']);
  Fr = F; Fr.CALLING = 'byref';
  ngen.gateway(Fr, dest);
  cppExplicit = fileread([dest, '/addBuiltin.cpp']);
  assert_isequal(cppExplicit, cppRef);

  rmdir(dest, 's');
catch ex
  if isdir(dest)
    try
      rmdir(dest, 's');
    catch
    end
  end
  rethrow(ex);
end
%=============================================================================
% An invalid CALLING value is rejected with a public identifier.
%=============================================================================
dest2 = strrep([tempdir(), 'ngen_byval_bad_', createGUID()], '\', '/');
mkdir(dest2);
Fbad = struct();
Fbad.NELSON_NAME = 'add';
Fbad.NELSON_NAMESPACE = '';
Fbad.MODULE_NAME = 'demo';
Fbad.SYMBOL = 'add';
Fbad.LANGUAGE = 'c';
Fbad.CALLING = 'bogus';
Fbad.VARIABLES = struct([]);
Fbad.VARIABLES(1).NAME = 'a'; Fbad.VARIABLES(1).TYPE = 'int32'; Fbad.VARIABLES(1).MODE = 'input';
Fbad.VARIABLES(2).NAME = 'add_result'; Fbad.VARIABLES(2).TYPE = 'int32'; Fbad.VARIABLES(2).MODE = 'output';
msg = '';
id = '';
try
  ngen.gateway(Fbad, dest2);
catch ex
  msg = ex.message;
  id = ex.identifier;
end
rmdir(dest2, 's');
assert_istrue(startsWith(id, 'ngen:invalidCallingConvention'));
%=============================================================================
