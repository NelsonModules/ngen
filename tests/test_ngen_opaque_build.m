%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% End-to-end proof that ngen binds a REAL opaque-handle C library: a create /
% use / free API whose handle type is an INCOMPLETE struct in the public header
% (typedef struct DemoCtx DemoCtx;) and a COMPLETE struct in the .c file.
%
%   (a) author the opaque-handle C library (democtx.h opaque + democtx.c real):
%         DemoCtx* democtx_new(int seed);   // returns a heap handle
%         int      democtx_next(DemoCtx*);  // uses the handle, returns a value
%         void     democtx_free(DemoCtx*);  // frees the handle
%       and compile it into a STATIC library with cmake;
%   (b) ngen.extension(header, NAME, dest, 'Library', staticlib, 'IncludeDir',
%       dir, 'Build', true) runs fromheader (opaque handles bound as uint64) ->
%       module -> gateway -> external-lib CMake wiring -> ngen.build;
%   (c) addmodule the built module and drive the handle from Nelson:
%         h  = NAME.democtx_new(int32(41));  % a uint64 handle
%         v1 = NAME.democtx_next(h);         % 42
%         v2 = NAME.democtx_next(h);         % 43  (same handle round-trips)
%         NAME.democtx_free(h);
%
% Gated on toolchain availability: skips cleanly when cmake is absent or when
% ngen.build raises ngen:toolchainNotFound (Nelson import libs / Eigen
% headers absent). SHORT tempdir paths keep the build command lines under limits.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
NAME = 'ohmod';
parent = ngen_oh_fwd([tempdir(), 'ngen_ohb_', createGUID()]);
loaded = false;

cmakeExe = ngen_oh_locate_cmake();
if isempty(cmakeExe)
  return % no cmake: skip cleanly
end

try
  mkdir(parent);

  % (a) Author the opaque-handle C library: the header exposes an INCOMPLETE
  % struct (a handle), the .c file defines the COMPLETE struct and the API.
  extDir = [parent, '/ext'];
  mkdir(extDir);
  filewrite([extDir, '/democtx.h'], { ...
    'typedef struct DemoCtx DemoCtx;', ...
    'DemoCtx* democtx_new(int seed);', ...
    'int democtx_next(DemoCtx* ctx);', ...
    'void democtx_free(DemoCtx* ctx);' });
  filewrite([extDir, '/democtx.c'], { ...
    '#include <stdlib.h>', ...
    '#include "democtx.h"', ...
    'struct DemoCtx { int value; };', ...
    'DemoCtx* democtx_new(int seed)', ...
    '{', ...
    '    struct DemoCtx* c = (struct DemoCtx*)malloc(sizeof(struct DemoCtx));', ...
    '    c->value = seed;', ...
    '    return c;', ...
    '}', ...
    'int democtx_next(DemoCtx* ctx)', ...
    '{', ...
    '    ctx->value = ctx->value + 1;', ...
    '    return ctx->value;', ...
    '}', ...
    'void democtx_free(DemoCtx* ctx)', ...
    '{', ...
    '    free(ctx);', ...
    '}' });
  filewrite([extDir, '/CMakeLists.txt'], { ...
    'cmake_minimum_required(VERSION 3.16)', ...
    'project(democtx C)', ...
    'add_library(democtx STATIC democtx.c)' });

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
  staticLib = ngen_oh_find_static_lib(extBuild);
  if isempty(staticLib)
    rmdir(parent, 's');
    return % fixture static library not produced: skip
  end

  % (b) Wrap the opaque-handle library into a full builtin module and build it.
  dest = [parent, '/d'];
  mkdir(dest);
  try
    r = ngen.extension([extDir, '/democtx.h'], NAME, dest, ...
      'Library', staticLib, 'IncludeDir', extDir, 'Build', true);
  catch ex
    if startsWith(ex.identifier, 'ngen:toolchainNotFound')
      rmdir(parent, 's');
      return % Nelson SDK absent: skip cleanly
    end
    rethrow(ex);
  end

  % The three functions bound with no stub; the handle functions carry the
  % opaque TYPE.
  assert_isequal(numel(r.descriptors), 3);
  assert_isequal(numel(r.stubs), 0);

  assert_istrue(iscell(r.artifacts));
  assert_isequal(numel(r.artifacts), 1);
  gatewayLib = ngen_oh_fwd(r.artifacts{1});
  assert_istrue(isfile(gatewayLib));

  % (c) Load the freshly built module and drive the real opaque handle.
  addmodule(r.module, NAME);
  loaded = true;

  h = democtx_new(int32(41));
  assert_isequal(class(h), 'uint64');   % the handle is a uint64 pointer value
  assert_istrue(h ~= 0);                % a non-null heap pointer

  v1 = democtx_next(h);
  assert_isequal(class(v1), 'int32');
  assert_isequal(double(v1), 42);

  % The SAME handle round-trips across calls (real stateful opaque object).
  v2 = democtx_next(h);
  assert_isequal(double(v2), 43);

  democtx_free(h);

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
function p = ngen_oh_fwd(p)
  p = strrep(p, '\', '/');
end
%=============================================================================
function exe = ngen_oh_locate_cmake()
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
function lib = ngen_oh_find_static_lib(buildDir)
  buildDir = strrep(buildDir, '\', '/');
  candidates = { ...
    [buildDir, '/Release/democtx.lib'], ...
    [buildDir, '/democtx.lib'], ...
    [buildDir, '/libdemoctx.a'], ...
    [buildDir, '/Release/libdemoctx.a'] };
  lib = '';
  for k = 1:numel(candidates)
    if isfile(candidates{k})
      lib = candidates{k};
      return
    end
  end
end
%=============================================================================
