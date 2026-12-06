%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen.extension 'ObjectApi': turn a flat C handle API (the 'Foo* create();
% int use(Foo*); void free(Foo*)' pattern) into an idiomatic Nelson
% 'classdef T < handle' with RAII auto-free. This test drives the DETECTION +
% classdef GENERATION only (no build): it authors handle-API headers, binds
% them with 'ObjectApi', and asserts the class map (ctor / methods / dtor), the
% generated functions/@T/T.m (calls to the right builtins with handle_, the
% delete-frees RAII guard, the handle spliced at its native position), the flat
% functions that stay flat, the no-destructor warning, the override map, and
% that the facade is ADDITIVE (the flat builtins are byte-identical).
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
% (1) Ctx create/get/set/destroy: one class, ctor + 2 methods + dtor.
%=============================================================================
parent = strrep([tempdir(), 'ngen_oa_', createGUID()], '\', '/');
try
  mkdir(parent);
  hdr = [parent, '/ctx.h'];
  filewrite(hdr, { ...
    'typedef struct Ctx Ctx;', ...
    'Ctx* ctx_create(int seed);', ...
    'int ctx_get(Ctx* c);', ...
    'void ctx_set(Ctx* c, int v);', ...
    'void ctx_destroy(Ctx* c);', ...
    'int unrelated_add(int a, int b);' });
  dest = [parent, '/d'];
  mkdir(dest);

  r = ngen.extension(hdr, 'ctxmod', dest, 'ObjectApi', true);

  % The flat builtins are all present (the facade is additive).
  assert_isequal(numel(r.descriptors), 5);
  assert_istrue(isfile([r.module, '/builtin/cpp/ctx_createBuiltin.cpp']));
  assert_istrue(isfile([r.module, '/builtin/cpp/ctx_getBuiltin.cpp']));

  % One class detected: Ctx.
  assert_istrue(r.objectApi);
  assert_isequal(numel(r.classes), 1);
  ci = r.classes{1};
  assert_isequal(ci.name, 'Ctx');
  assert_isequal(ci.handle_type, 'Ctx');
  assert_istrue(ci.hasDestructor);
  assert_isequal(ci.destructor, 'ctx_destroy');

  % One constructor bound to ctx_create.
  assert_isequal(numel(ci.constructors), 1);
  assert_isequal(ci.constructors{1}.builtin, 'ctx_create');
  assert_isequal(ci.constructors{1}.nargs, 1);

  % Two methods: get (handle first, no user args) and set (handle first, 1 arg).
  members = {};
  for k = 1:numel(ci.methods)
    members{end + 1} = ci.methods{k}.member;
  end
  assert_istrue(any(strcmp(members, 'get')));
  assert_istrue(any(strcmp(members, 'set')));
  mget = ngen_oa_test_method(ci, 'get');
  assert_isequal(mget.builtin, 'ctx_get');
  assert_isequal(mget.handle_pos, 1);
  assert_isequal(mget.nargs, 0);
  mset = ngen_oa_test_method(ci, 'set');
  assert_isequal(mset.builtin, 'ctx_set');
  assert_isequal(mset.nargs, 1);

  % The unrelated scalar function stays flat.
  assert_istrue(any(strcmp(r.flatFunctions, 'unrelated_add')));

  % The generated classdef facade.
  assert_isequal(numel(r.classdefFiles), 1);
  classFile = r.classdefFiles{1};
  assert_istrue(isfile(classFile));
  assert_istrue(~isempty(strfind(classFile, '/functions/@Ctx/Ctx.m')));
  cls = fileread(classFile);
  assert_istrue(contains(cls, 'classdef Ctx < handle'));
  assert_istrue(contains(cls, 'handle_ = uint64(0)'));
  assert_istrue(contains(cls, 'obj.handle_ = ctx_create(varargin{:})'));
  assert_istrue(contains(cls, 'function result = get(obj, varargin)'));
  assert_istrue(contains(cls, 'result = ctx_get(obj.handle_, varargin{:})'));
  assert_istrue(contains(cls, 'function set(obj, varargin)'));
  assert_istrue(contains(cls, 'ctx_set(obj.handle_, varargin{:})'));
  % RAII: delete frees on clear / scope-exit, guarded against a double free.
  assert_istrue(contains(cls, 'function delete(obj)'));
  assert_istrue(contains(cls, 'if obj.handle_ ~= 0'));
  assert_istrue(contains(cls, 'ctx_destroy(obj.handle_)'));
  assert_istrue(contains(cls, 'obj.handle_ = uint64(0)'));
  assert_istrue(contains(cls, 'function tf = isvalid_handle(obj)'));

  rmdir(parent, 's');
catch ex
  if isdir(parent)
    try
      rmdir(parent, 's');
    catch
    end
  end
  rethrow(ex);
end
%=============================================================================
% (2) ADDITIVE: with vs without ObjectApi, the flat builtin sources are
%     byte-identical (ObjectApi only adds the @T/T.m facade).
%=============================================================================
parent = strrep([tempdir(), 'ngen_oa_add_', createGUID()], '\', '/');
try
  mkdir(parent);
  hdr = [parent, '/ctx.h'];
  filewrite(hdr, { ...
    'typedef struct Ctx Ctx;', ...
    'Ctx* ctx_create(int seed);', ...
    'int ctx_get(Ctx* c);', ...
    'void ctx_destroy(Ctx* c);' });

  d0 = [parent, '/flat'];
  mkdir(d0);
  ngen.extension(hdr, 'ctxmod', d0, 'ObjectApi', false);
  d1 = [parent, '/oo'];
  mkdir(d1);
  ngen.extension(hdr, 'ctxmod', d1, 'ObjectApi', true);

  flatCpp = fileread([d0, '/ctxmod/builtin/cpp/ctx_getBuiltin.cpp']);
  ooCpp = fileread([d1, '/ctxmod/builtin/cpp/ctx_getBuiltin.cpp']);
  assert_isequal(flatCpp, ooCpp);

  % The @Ctx facade exists ONLY with ObjectApi.
  assert_isfalse(isdir([d0, '/ctxmod/functions/@Ctx']));
  assert_istrue(isfile([d1, '/ctxmod/functions/@Ctx/Ctx.m']));

  rmdir(parent, 's');
catch ex
  if isdir(parent)
    try
      rmdir(parent, 's');
    catch
    end
  end
  rethrow(ex);
end
%=============================================================================
% (3) Handle NOT first + a class with NO destructor (warn, no RAII).
%=============================================================================
parent = strrep([tempdir(), 'ngen_oa_pos_', createGUID()], '\', '/');
try
  mkdir(parent);
  hdr = [parent, '/blob.h'];
  filewrite(hdr, { ...
    'typedef struct Blob Blob;', ...
    'Blob* blob_new(int cap);', ...
    'int blob_write(int fd, Blob* b);' });     % handle is the 2nd parameter
  dest = [parent, '/d'];
  mkdir(dest);

  r = ngen.extension(hdr, 'blobmod', dest, 'ObjectApi', true);

  assert_isequal(numel(r.classes), 1);
  ci = r.classes{1};
  assert_isequal(ci.name, 'Blob');
  assert_isfalse(ci.hasDestructor);
  mwrite = ngen_oa_test_method(ci, 'write');
  assert_isequal(mwrite.handle_pos, 2);  % handle detected in its native position

  % The no-destructor case is reported as a warning (RAII cannot auto-free).
  assert_istrue(~isempty(r.objectApiWarnings));

  cls = fileread(r.classdefFiles{1});
  % The handle is spliced at position 2 so the native call order is preserved.
  assert_istrue(contains(cls, 'args = [varargin(1:1), {obj.handle_}, varargin(2:end)]'));
  assert_istrue(contains(cls, 'result = blob_write(args{:})'));
  % No destructor -> no delete method is generated.
  assert_isfalse(contains(cls, 'function delete(obj)'));

  rmdir(parent, 's');
catch ex
  if isdir(parent)
    try
      rmdir(parent, 's');
    catch
    end
  end
  rethrow(ex);
end
%=============================================================================
% (4) Override map: rename the class, rename a method, force a role.
%=============================================================================
parent = strrep([tempdir(), 'ngen_oa_ovr_', createGUID()], '\', '/');
try
  mkdir(parent);
  hdr = [parent, '/ctx.h'];
  filewrite(hdr, { ...
    'typedef struct Ctx Ctx;', ...
    'Ctx* ctx_create(int seed);', ...
    'int ctx_get(Ctx* c);', ...
    'void ctx_destroy(Ctx* c);' });
  dest = [parent, '/d'];
  mkdir(dest);

  ov = struct();
  ov.class = struct('Ctx', 'Context');       % rename the class
  ov.method = struct('ctx_get', 'value');     % rename the method
  r = ngen.extension(hdr, 'ctxmod', dest, 'ObjectApi', ov);

  assert_isequal(numel(r.classes), 1);
  ci = r.classes{1};
  assert_isequal(ci.name, 'Context');
  assert_istrue(isfile([r.module, '/functions/@Context/Context.m']));
  cls = fileread([r.module, '/functions/@Context/Context.m']);
  assert_istrue(contains(cls, 'classdef Context < handle'));
  assert_istrue(contains(cls, 'function result = value(obj, varargin)'));
  assert_istrue(contains(cls, 'result = ctx_get(obj.handle_, varargin{:})'));

  rmdir(parent, 's');
catch ex
  if isdir(parent)
    try
      rmdir(parent, 's');
    catch
    end
  end
  rethrow(ex);
end
%=============================================================================
function m = ngen_oa_test_method(ci, member)
  m = [];
  for k = 1:numel(ci.methods)
    if strcmp(ci.methods{k}.member, member)
      m = ci.methods{k};
      return
    end
  end
  error(['method not found: ', member]);
end
%=============================================================================
