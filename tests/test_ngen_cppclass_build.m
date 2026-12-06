%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Landmark end-to-end proof that ngen.cppclass wraps a REAL C++ class and drives
% it from Nelson as a classdef:
%
%   (a) author a tiny C++ class (counter.hpp + counter.cpp) and compile the
%       implementation into a STATIC library with cmake (its C++ symbols link
%       straight into the generated builtin gateway library);
%   (b) ngen.cppclass(header, NAME, dest, 'Library', lib, 'Build', true) runs the
%       clang preflight -> parse -> extern "C" shim -> module -> gateway ->
%       classdef -> external-lib CMake wiring -> ngen.build;
%   (c) addmodule the built module and drive the class from Nelson:
%         c  = Counter(int32(41));
%         c.next()  == 42
%         c.next()  == 43     (the SAME native object round-trips)
%         c.add(int32(2), int32(3)) == 5
%         delete(c)           (calls the C++ destructor through the shim)
%
% Gated on toolchain + clang: skips cleanly when cmake is absent, when
% ngen.cppclass raises ngen:clangRequired (libclang cannot be provisioned)
% or when ngen.build raises ngen:toolchainNotFound (Nelson SDK absent).
% SHORT tempdir paths keep the build command lines under limits.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
NAME = 'ccbmod';
parent = ngen_cc_fwd([tempdir(), 'ngen_ccb_', createGUID()]);
loaded = false;

cmakeExe = ngen_cc_locate_cmake();
if isempty(cmakeExe)
  return % no cmake: skip cleanly
end

try
  mkdir(parent);

  % (a) Author the C++ class: the header declares it, the .cpp implements it.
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
  filewrite([extDir, '/counter.cpp'], { ...
    '#include "counter.hpp"', ...
    'Counter::Counter(int s) : v(s) {}', ...
    'int Counter::next() { v = v + 1; return v; }', ...
    'int Counter::add(int a, int b) { return a + b; }', ...
    'Counter::~Counter() {}' });
  filewrite([extDir, '/CMakeLists.txt'], { ...
    'cmake_minimum_required(VERSION 3.16)', ...
    'project(counter CXX)', ...
    'add_library(counter STATIC counter.cpp)' });

  % (b0) Compile the class implementation into a static library.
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
  staticLib = ngen_cc_find_static_lib(extBuild);
  if isempty(staticLib)
    rmdir(parent, 's');
    return % fixture static library not produced: skip
  end

  % (b) Bind the C++ class into a full builtin module and build it.
  dest = [parent, '/d'];
  mkdir(dest);
  try
    r = ngen.cppclass([extDir, '/counter.hpp'], NAME, dest, ...
      'Library', staticLib, 'Build', true);
  catch ex
    if startsWith(ex.identifier, 'ngen:clangRequired') || ...
        startsWith(ex.identifier, 'ngen:toolchainNotFound')
      rmdir(parent, 's');
      return % clang or Nelson SDK absent: skip cleanly
    end
    rethrow(ex);
  end

  assert_isequal(numel(r.classes), 1);
  assert_istrue(iscell(r.artifacts));
  assert_isequal(numel(r.artifacts), 1);
  gatewayLib = ngen_cc_fwd(r.artifacts{1});
  assert_istrue(isfile(gatewayLib));

  % (c) Load the freshly built module and drive the real C++ object.
  addmodule(r.module, NAME);
  loaded = true;

  c = Counter(int32(41));
  assert_isequal(class(c), 'Counter');

  v1 = c.next();
  assert_isequal(class(v1), 'int32');
  assert_isequal(double(v1), 42);

  % The SAME native object round-trips across calls (real stateful C++ object).
  v2 = c.next();
  assert_isequal(double(v2), 43);

  s = c.add(int32(2), int32(3));
  assert_isequal(double(s), 5);

  % The destructor runs through the shim.
  delete(c);
  clear c;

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
function p = ngen_cc_fwd(p)
  p = strrep(p, '\', '/');
end
%=============================================================================
function exe = ngen_cc_locate_cmake()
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
function lib = ngen_cc_find_static_lib(buildDir)
  buildDir = strrep(buildDir, '\', '/');
  candidates = { ...
    [buildDir, '/Release/counter.lib'], ...
    [buildDir, '/counter.lib'], ...
    [buildDir, '/libcounter.a'], ...
    [buildDir, '/Release/libcounter.a'] };
  lib = '';
  for k = 1:numel(candidates)
    if isfile(candidates{k})
      lib = candidates{k};
      return
    end
  end
end
%=============================================================================
