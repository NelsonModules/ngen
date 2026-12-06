%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Landmark end-to-end proof that ngen.extension 'ObjectApi' turns a REAL flat C
% handle API into a Nelson 'classdef < handle' object with RAII auto-free:
%
%   (a) author a real opaque-handle C library (ctx.h opaque handle + ctx.c real
%       struct) with a create / get / set / destroy API AND a flat live-count
%       function that a static counter drives, then compile it into a STATIC
%       library with cmake;
%   (b) ngen.extension(header, NAME, dest, 'Library', lib, 'ObjectApi', true,
%       'Build', true) runs fromheader -> module -> gateway -> detect the handle
%       class -> emit the classdef facade -> external-lib CMake wiring ->
%       ngen.build;
%   (c) addmodule the built module and drive the object from Nelson:
%         o = Ctx(int32(41));       % ctx_create, stores a uint64 handle
%         o.set(int32(7));          % ctx_set(handle, 7)
%         assert o.get() == 7       % ctx_get(handle) round-trips
%         ctx_live_count() == 1     % one live native object
%         delete(o)                 % RAII: ctx_destroy(handle) runs
%         ctx_live_count() == 0     % PROOF the destructor ran (no leak, no crash)
%         delete(o)                 % double-free guard: safe no-op
%
% Gated on toolchain: skips cleanly when cmake is absent or when ngen.build
% raises ngen:toolchainNotFound. SHORT tempdir paths keep command lines
% under limits.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
NAME = 'oactx';
parent = ngen_oa_fwd([tempdir(), 'ngen_oab_', createGUID()]);
loaded = false;

cmakeExe = ngen_oa_locate_cmake();
if isempty(cmakeExe)
  return % no cmake: skip cleanly
end

try
  mkdir(parent);

  % (a) Author the opaque-handle C library. The header exposes an INCOMPLETE
  % struct (a handle); the .c defines the COMPLETE struct, the create/use/free
  % API and a static live-object counter (a flat query, no handle -> stays flat).
  extDir = [parent, '/ext'];
  mkdir(extDir);
  filewrite([extDir, '/ctx.h'], { ...
    'typedef struct Ctx Ctx;', ...
    'Ctx* ctx_create(int seed);', ...
    'int ctx_get(Ctx* c);', ...
    'void ctx_set(Ctx* c, int v);', ...
    'void ctx_destroy(Ctx* c);', ...
    'int ctx_live_count(void);' });
  filewrite([extDir, '/ctx.c'], { ...
    '#include <stdlib.h>', ...
    '#include "ctx.h"', ...
    'struct Ctx { int value; };', ...
    'static int g_live = 0;', ...
    'Ctx* ctx_create(int seed)', ...
    '{', ...
    '    struct Ctx* c = (struct Ctx*)malloc(sizeof(struct Ctx));', ...
    '    c->value = seed;', ...
    '    g_live = g_live + 1;', ...
    '    return c;', ...
    '}', ...
    'int ctx_get(Ctx* c)', ...
    '{', ...
    '    return c->value;', ...
    '}', ...
    'void ctx_set(Ctx* c, int v)', ...
    '{', ...
    '    c->value = v;', ...
    '}', ...
    'void ctx_destroy(Ctx* c)', ...
    '{', ...
    '    if (c) { free(c); g_live = g_live - 1; }', ...
    '}', ...
    'int ctx_live_count(void)', ...
    '{', ...
    '    return g_live;', ...
    '}' });
  filewrite([extDir, '/CMakeLists.txt'], { ...
    'cmake_minimum_required(VERSION 3.16)', ...
    'project(ctx C)', ...
    'add_library(ctx STATIC ctx.c)' });

  % (b0) Compile the external static library with cmake.
  extBuild = [extDir, '/build'];
  cfg = ['"', cmakeExe, '" -S "', extDir, '" -B "', extBuild, '"'];
  if ispc()
    cfg = [cfg, ' -A x64'];
  end
  [s1, o1] = system(cfg);
  if s1 ~= 0
    rmdir(parent, 's');
    return % cannot configure the fixture library: skip
  end
  [s2, o2] = system(['"', cmakeExe, '" --build "', extBuild, '" --config Release']);
  if s2 ~= 0
    rmdir(parent, 's');
    return % cannot build the fixture library: skip
  end
  staticLib = ngen_oa_find_static_lib(extBuild);
  if isempty(staticLib)
    rmdir(parent, 's');
    return % fixture static library not produced: skip
  end

  % (b) Wrap the handle library into an OO builtin module and build it.
  dest = [parent, '/d'];
  mkdir(dest);
  try
    r = ngen.extension([extDir, '/ctx.h'], NAME, dest, ...
      'Library', staticLib, 'IncludeDir', extDir, 'ObjectApi', true, 'Build', true);
  catch ex
    if startsWith(ex.identifier, 'ngen:toolchainNotFound')
      rmdir(parent, 's');
      return % Nelson SDK absent: skip cleanly
    end
    rethrow(ex);
  end

  % The class was detected and its facade generated.
  assert_isequal(numel(r.classes), 1);
  assert_isequal(r.classes{1}.name, 'Ctx');
  assert_istrue(r.classes{1}.hasDestructor);
  assert_istrue(isfile([r.module, '/functions/@Ctx/Ctx.m']));
  assert_istrue(iscell(r.artifacts));
  assert_isequal(numel(r.artifacts), 1);
  assert_istrue(isfile(ngen_oa_fwd(r.artifacts{1})));

  % (c) Load the freshly built module and drive the REAL object.
  addmodule(r.module, NAME);
  loaded = true;

  o = Ctx(int32(41));
  assert_isequal(class(o), 'Ctx');
  assert_isequal(double(o.get()), 41);

  o.set(int32(7));
  assert_isequal(double(o.get()), 7);   % the native object round-trips

  % One live native object right now (the flat query proves creation happened).
  assert_isequal(double(ctx_live_count()), 1);

  % RAII: delete(obj) runs the generated destructor -> ctx_destroy(handle).
  delete(o);
  assert_isequal(double(ctx_live_count()), 0);   % PROOF the destructor ran

  % Double-free guard: the handle was nulled, so a second delete is a safe no-op
  % (no crash, the live count stays balanced).
  delete(o);
  assert_isequal(double(ctx_live_count()), 0);
  clear o;   % clearing an already-freed object: no crash

  % A second object freed with delete() balances the live count again.
  o2 = Ctx(int32(5));
  assert_isequal(double(ctx_live_count()), 1);
  delete(o2);
  assert_isequal(double(ctx_live_count()), 0);
  clear o2;

  removemodule(NAME);
  loaded = false;
  rmdir(parent, 's');
catch ex
  if loaded
    try
      removemodule(NAME);
    catch
    end
  end
  if isdir(parent)
    try
      rmdir(parent, 's');
    catch
    end
  end
  rethrow(ex);
end
%=============================================================================
function p = ngen_oa_fwd(p)
  p = strrep(p, '\', '/');
end
%=============================================================================
function exe = ngen_oa_locate_cmake()
  exe = '';
  [st, ~] = system('cmake --version');
  if st == 0
    exe = 'cmake';
    return
  end
  cand = 'C:/Program Files/CMake/bin/cmake.exe';
  if isfile(cand)
    exe = cand;
  end
end
%=============================================================================
function lib = ngen_oa_find_static_lib(buildDir)
  buildDir = strrep(buildDir, '\', '/');
  candidates = { ...
    [buildDir, '/Release/ctx.lib'], ...
    [buildDir, '/ctx.lib'], ...
    [buildDir, '/libctx.a'], ...
    [buildDir, '/Release/libctx.a'] };
  lib = '';
  for k = 1:numel(candidates)
    if isfile(candidates{k})
      lib = candidates{k};
      return
    end
  end
end
%=============================================================================
