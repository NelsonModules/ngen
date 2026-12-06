%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen.cppclass binds a C++ class into a Nelson classdef (the SWIG-level "wrap a
% C++ class" capability). This test drives the parse -> descriptor -> shim ->
% classdef generation (NO build): it authors a small header, binds it, and
% asserts the class descriptor (constructor, two scalar methods, destructor), the
% generated extern "C" shim .cpp and the generated classdef wrapper.
%
% Gated on clang.cindex: ngen.cppclass raises ngen:clangRequired when the
% libclang python binding cannot be provisioned, and this test then skips cleanly.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
NAME = 'ccmod';
parent = strrep([tempdir(), 'ngen_cc_', createGUID()], '\', '/');
try
  mkdir(parent);

  extDir = [parent, '/ext'];
  mkdir(extDir);
  filewrite([extDir, '/counter.hpp'], { ...
    'class Counter {', ...
    '    int v;', ...
    'public:', ...
    '    Counter(int s);', ...
    '    int next();', ...
    '    int add(int a, int b);', ...
    '    ~Counter();', ...
    '};' });

  dest = [parent, '/dest'];
  mkdir(dest);

  try
    r = ngen.cppclass([extDir, '/counter.hpp'], NAME, dest);
  catch ex
    if startsWith(ex.identifier, 'ngen:clangRequired')
      rmdir(parent, 's');
      return % clang.cindex cannot be provisioned: skip cleanly
    end
    rethrow(ex);
  end

  % --- Class descriptor: one class, one ctor, two methods, a destructor. -----
  assert_isequal(numel(r.classes), 1);
  cd = r.classes{1};
  assert_isequal(cd.name, 'Counter');
  assert_isequal(cd.cpp_class, 'Counter');
  assert_isequal(numel(cd.constructors), 1);
  assert_isequal(cd.constructors(1).builtin, 'Counter_new');
  assert_isequal(cd.constructors(1).nargs, 1);
  assert_isequal(numel(cd.methods), 2);
  assert_istrue(cd.destructor.present);
  assert_isequal(cd.destructor.builtin, 'Counter_delete');

  members = {cd.methods.member};
  assert_istrue(any(strcmp(members, 'next')));
  assert_istrue(any(strcmp(members, 'add')));

  % --- Gateway descriptors: 4 shim builtins (new, next, add, delete). --------
  builtinNames = {r.descriptors.NELSON_NAME};
  assert_istrue(any(strcmp(builtinNames, 'Counter_new')));
  assert_istrue(any(strcmp(builtinNames, 'Counter_next')));
  assert_istrue(any(strcmp(builtinNames, 'Counter_add')));
  assert_istrue(any(strcmp(builtinNames, 'Counter_delete')));

  % The constructor descriptor: int input, opaque handle output.
  fnew = r.descriptors(strcmp(builtinNames, 'Counter_new'));
  assert_isequal(fnew.CALLING, 'byval');
  assert_isequal(fnew.VARIABLES(1).TYPE, 'int32');
  assert_isequal(fnew.VARIABLES(1).MODE, 'input');
  assert_isequal(fnew.VARIABLES(end).TYPE, 'opaque');
  assert_isequal(fnew.VARIABLES(end).MODE, 'output');

  % The add method descriptor: opaque self + two int inputs, int output.
  fadd = r.descriptors(strcmp(builtinNames, 'Counter_add'));
  assert_isequal(fadd.VARIABLES(1).NAME, 'self');
  assert_isequal(fadd.VARIABLES(1).TYPE, 'opaque');
  assert_isequal(numel(fadd.VARIABLES), 4); % self, a, b, result
  assert_isequal(fadd.VARIABLES(end).MODE, 'output');
  assert_isequal(fadd.VARIABLES(end).TYPE, 'int32');

  % --- The generated extern "C" shim .cpp. -----------------------------------
  assert_istrue(isfile(r.shimFile));
  shim = fileread(r.shimFile);
  assert_istrue(contains(shim, '#include "counter.hpp"'));
  assert_istrue(contains(shim, 'extern "C"'));
  assert_istrue(contains(shim, 'void* Counter_new(int s)'));
  assert_istrue(contains(shim, 'new Counter(s)'));
  assert_istrue(contains(shim, 'int Counter_next(void* self)'));
  assert_istrue(contains(shim, 'static_cast<Counter*>(self)->next()'));
  assert_istrue(contains(shim, 'int Counter_add(void* self, int a, int b)'));
  assert_istrue(contains(shim, 'static_cast<Counter*>(self)->add(a, b)'));
  assert_istrue(contains(shim, 'void Counter_delete(void* self)'));
  assert_istrue(contains(shim, 'delete static_cast<Counter*>(self)'));
  assert_istrue(contains(shim, 'catch (...)'));

  % --- The generated classdef handle wrapper. --------------------------------
  assert_isequal(numel(r.classdefFiles), 1);
  assert_istrue(isfile(r.classdefFiles{1}));
  cls = fileread(r.classdefFiles{1});
  assert_istrue(contains(cls, 'classdef Counter < handle'));
  assert_istrue(contains(cls, 'handle_'));
  assert_istrue(contains(cls, 'obj.handle_ = Counter_new(varargin{:})'));
  assert_istrue(contains(cls, 'function result = next(obj, varargin)'));
  assert_istrue(contains(cls, 'result = Counter_next(obj.handle_, varargin{:})'));
  assert_istrue(contains(cls, 'function result = add(obj, varargin)'));
  assert_istrue(contains(cls, 'function delete(obj)'));
  assert_istrue(contains(cls, 'Counter_delete(obj.handle_)'));

  % --- The gateway builtin sources were generated. ---------------------------
  assert_istrue(isfile([r.module, '/builtin/cpp/Counter_newBuiltin.cpp']));
  assert_istrue(isfile([r.module, '/builtin/cpp/Gateway.cpp']));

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
