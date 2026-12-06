%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Capstone end-to-end build test for ngen.extension (roadmap Phase 4, item 10).
% This is the real proof that the whole pipeline links a THIRD-PARTY library
% into a generated Nelson builtin and runs:
%
%   (a) author a tiny external C library (myext.h + myext.c) exposing two clean
%       functions, and compile it into a STATIC library with cmake (so its
%       symbols link straight into the builtin gateway shared library - no
%       runtime DLL-path issue);
%   (b) ngen.extension(header, NAME, dest, 'Library', staticlib, 'IncludeDir',
%       dir, 'Build', true) runs fromheader -> module -> gateway ->
%       external-lib CMake wiring -> ngen.build;
%   (c) addmodule the built module and CALL the generated builtins, asserting
%       the native code ran through the linked static library:
%         myext_add(int32(2), int32(3))  == 5
%         myext_scale(2.0, 3.0)          == 6.0
%
% ngen.fromheader reads the C header as an ordinary by-value ABI (CALLING =
% 'byval'), so the generated wrapper passes scalars BY VALUE and captures the
% native return value. The fixture library therefore exposes the ordinary C
% symbols the header declares (myext.c == myext.h).
%
% Gated on toolchain availability: skips cleanly when cmake is absent (cannot
% build the fixture static library) or when ngen.build raises
% ngen:toolchainNotFound (Nelson import libs / Eigen headers absent).
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
NAME = 'myextmod';
parent = ngen_ext_fwd([tempdir(), 'ngen_extb_', createGUID()]);
loaded = false;

cmakeExe = ngen_ext_locate_cmake();
if isempty(cmakeExe)
  return % no cmake: skip cleanly
end

try
  mkdir(parent);

  % (a) Author the external library. The header is the ordinary by-value C
  % interface ngen.fromheader reads; the implementation provides exactly those
  % by-value symbols (scalars by value, result returned) the generated gateway
  % calls.
  extDir = [parent, '/ext'];
  mkdir(extDir);
  filewrite([extDir, '/myext.h'], { ...
    'int myext_add(int a, int b);', ...
    'double myext_scale(double x, double factor);' });
  filewrite([extDir, '/myext.c'], { ...
    'int myext_add(int a, int b)', ...
    '{', ...
    '    return a + b;', ...
    '}', ...
    'double myext_scale(double x, double factor)', ...
    '{', ...
    '    return x * factor;', ...
    '}' });
  filewrite([extDir, '/CMakeLists.txt'], { ...
    'cmake_minimum_required(VERSION 3.16)', ...
    'project(myext C)', ...
    'add_library(myext STATIC myext.c)' });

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
  staticLib = ngen_ext_find_static_lib(extBuild);
  if isempty(staticLib)
    rmdir(parent, 's');
    return % fixture static library not produced: skip
  end

  % (b) Wrap the library into a full builtin module and build it.
  dest = [parent, '/dest'];
  mkdir(dest);
  try
    r = ngen.extension([extDir, '/myext.h'], NAME, dest, ...
      'Library', staticLib, 'IncludeDir', extDir, 'Build', true);
  catch ex
    if startsWith(ex.identifier, 'ngen:toolchainNotFound')
      rmdir(parent, 's');
      return % Nelson SDK absent: skip cleanly
    end
    rethrow(ex);
  end

  assert_istrue(iscell(r.artifacts));
  assert_isequal(numel(r.artifacts), 1);
  gatewayLib = ngen_ext_fwd(r.artifacts{1});
  assert_istrue(isfile(gatewayLib));

  % The external-lib wiring must be present in the built module.
  assert_istrue(isfile([r.module, '/external_libs.json']));

  % The gateway library must land in builtin/ under the name addgateway resolves.
  capName = [upper(NAME(1)), NAME(2:end)];
  expectedLib = [r.module, '/builtin/libnls', capName, '_builtin', ngen_ext_shared_ext()];
  assert_isequal(gatewayLib, expectedLib);

  % (c) Load the freshly built module and call the builtins for real. This runs
  % the native symbols that came from the linked static library.
  addmodule(r.module, NAME);
  loaded = true;

  R = myext_add(int32(2), int32(3));
  assert_isequal(class(R), 'int32');
  assert_isequal(double(R), 5);

  S = myext_scale(2.0, 3.0);
  assert_isequal(class(S), 'double');
  assert_isequal(S, 6.0);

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
function p = ngen_ext_fwd(p)
  p = strrep(p, '\', '/');
end
%=============================================================================
function exe = ngen_ext_locate_cmake()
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
function lib = ngen_ext_find_static_lib(buildDir)
  buildDir = strrep(buildDir, '\', '/');
  candidates = { ...
    [buildDir, '/Release/myext.lib'], ...
    [buildDir, '/myext.lib'], ...
    [buildDir, '/libmyext.a'], ...
    [buildDir, '/Release/libmyext.a'] };
  lib = '';
  for k = 1:numel(candidates)
    if isfile(candidates{k})
      lib = candidates{k};
      return
    end
  end
end
%=============================================================================
function ext = ngen_ext_shared_ext()
  if ispc()
    ext = '.dll';
  elseif ismac()
    ext = '.dylib';
  else
    ext = '.so';
  end
end
%=============================================================================
