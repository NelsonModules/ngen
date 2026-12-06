%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Opaque-handle binding: a raw C pointer (Foo* / void* / a type the typemap
% marks 'opaque') is carried across the ABI as the pointer and represented on
% the Nelson side as a uint64 scalar holding the pointer value. This is the
% SWIG-level capability that lets ngen wrap a create/use/free C API:
%   Foo* create();  int use(Foo*);  void free(Foo*);
% (1) ngen.gateway emits the uint64 <-> pointer cast code for an opaque param
%     (input handle) and an opaque return (output handle).
% (2) ngen.fromheader on 'typedef struct Ctx Ctx; Ctx* ctx_new(int); int
%     ctx_next(Ctx*); void ctx_free(Ctx*);' yields 3 BINDABLE functions (handle
%     in and handle out), with NO stub - the opaque typedef is understood.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
% (1) Gateway generation: opaque input, opaque return.
%=============================================================================
dest = strrep([tempdir(), 'ngen_opaque_', createGUID()], '\', '/');
try
  mkdir(dest);

  % Ctx* ctx_new(int seed): byval, int input, opaque (handle) return.
  Fnew = struct();
  Fnew.NELSON_NAME = 'ctx_new'; Fnew.NELSON_NAMESPACE = ''; Fnew.MODULE_NAME = 'ctxlib';
  Fnew.SYMBOL = 'ctx_new'; Fnew.LANGUAGE = 'c'; Fnew.CALLING = 'byval';
  Fnew.VARIABLES = struct([]);
  Fnew.VARIABLES(1).NAME = 'seed'; Fnew.VARIABLES(1).TYPE = 'int32'; Fnew.VARIABLES(1).MODE = 'input';
  Fnew.VARIABLES(2).NAME = 'h'; Fnew.VARIABLES(2).TYPE = 'opaque'; Fnew.VARIABLES(2).MODE = 'output';

  % int ctx_next(Ctx* ctx): byval, opaque (handle) input, int return.
  Fnext = struct();
  Fnext.NELSON_NAME = 'ctx_next'; Fnext.NELSON_NAMESPACE = ''; Fnext.MODULE_NAME = 'ctxlib';
  Fnext.SYMBOL = 'ctx_next'; Fnext.LANGUAGE = 'c'; Fnext.CALLING = 'byval';
  Fnext.VARIABLES = struct([]);
  Fnext.VARIABLES(1).NAME = 'ctx'; Fnext.VARIABLES(1).TYPE = 'opaque'; Fnext.VARIABLES(1).MODE = 'input';
  Fnext.VARIABLES(2).NAME = 'v'; Fnext.VARIABLES(2).TYPE = 'int32'; Fnext.VARIABLES(2).MODE = 'output';

  ngen.gateway([Fnew, Fnext], dest);

  cppNew = fileread([dest, '/ctx_newBuiltin.cpp']);
  % <cstdint> pulled in for uintptr_t.
  assert_istrue(contains(cppNew, '#include <cstdint>'));
  % The extern return type is the raw pointer (void*); the int input is by value.
  assert_istrue(contains(cppNew, 'extern void* ctx_new ( int32 SEED);'));
  % The returned pointer is captured as a uint64 handle value.
  assert_istrue(contains(cppNew, 'uint64 *h_output_ptr = (uint64*)ArrayOf::allocateArrayOf(NLS_UINT64, (indexType)1, stringVector(), true);'));
  assert_istrue(contains(cppNew, 'h_output_ptr[0] = (uint64)(uintptr_t)(ctx_new ( *seed_ptr));'));

  cppNext = fileread([dest, '/ctx_nextBuiltin.cpp']);
  % The opaque input is read as a uint64 scalar and cast back to the raw pointer.
  assert_istrue(contains(cppNext, 'extern int32 ctx_next ( void* CTX);'));
  assert_istrue(contains(cppNext, 'uint64 ctx_handle = ctx.asUint64Scalar();'));
  assert_istrue(contains(cppNext, 'void* ctx_ptr = (void*)(uintptr_t)ctx_handle;'));
  % The handle pointer is passed by value (not dereferenced) to the native call.
  assert_istrue(contains(cppNext, 'v_output_ptr[0] = ctx_next ( ctx_ptr);'));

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
% (2) ngen.fromheader binds a create/use/free opaque-handle C API end to end.
%=============================================================================
hdr = [tempdir(), 'ngen_opaque_hdr_', createGUID(), '.h'];
try
  filewrite(hdr, { ...
    'typedef struct Ctx Ctx;', ...
    'Ctx* ctx_new(int seed);', ...
    'int ctx_next(Ctx* ctx);', ...
    'void ctx_free(Ctx* ctx);' });

  [D, report] = ngen.fromheader(hdr, 'Module', 'ctxlib');

  % Three functions bind; the opaque typedef is consumed, so there is NO stub.
  assert_isequal(report.descriptorCount, 3);
  assert_isequal(report.stubCount, 0);

  % ctx_new: int seed in, opaque handle out (the return value).
  f = ngen_op_fun(D, 'ctx_new');
  assert_isequal(ngen_op_var(f, 'seed').TYPE, 'int32');
  assert_isequal(ngen_op_var(f, 'ctx_new_result').TYPE, 'opaque');
  assert_isequal(ngen_op_var(f, 'ctx_new_result').MODE, 'output');

  % ctx_next: opaque handle in, int out.
  f = ngen_op_fun(D, 'ctx_next');
  assert_isequal(ngen_op_var(f, 'ctx').TYPE, 'opaque');
  assert_isequal(ngen_op_var(f, 'ctx').MODE, 'input');
  assert_isequal(ngen_op_var(f, 'ctx_next_result').TYPE, 'int32');

  % ctx_free: opaque handle in, void return (no output).
  f = ngen_op_fun(D, 'ctx_free');
  assert_isequal(ngen_op_var(f, 'ctx').TYPE, 'opaque');
  assert_isequal(numel(f.VARIABLES), 1);

  % The header binds CLEAN: an opaque handle carries no MODE/DIMENSION ambiguity.
  assert_isequal(report.cleanCount, 3);

  delete(hdr);
catch ex
  if isfile(hdr)
    delete(hdr);
  end
  rethrow(ex);
end
%=============================================================================
function f = ngen_op_fun(D, name)
  f = [];
  for k = 1:numel(D)
    if strcmp(D(k).NELSON_NAME, name)
      f = D(k);
      return
    end
  end
  error(['function not found: ', name]);
end
%=============================================================================
function v = ngen_op_var(f, name)
  v = [];
  for k = 1:numel(f.VARIABLES)
    if strcmp(f.VARIABLES(k).NAME, name)
      v = f.VARIABLES(k);
      return
    end
  end
  error(['variable not found: ', name]);
end
%=============================================================================
