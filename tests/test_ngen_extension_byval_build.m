%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% End-to-end proof that ngen.extension binds an ORDINARY (by-value) C library.
% Unlike the Fortran/by-reference ABI, a normal C library passes scalars BY
% VALUE and returns via the return value. ngen.fromheader reads a C header as
% CALLING = 'byval', so the generated wrapper matches those plain C symbols with
% NO hand-written shim:
%
%   (a) author a NORMAL by-value C library (myext_byval.h + .c):
%         int    myadd(int a, int b)          { return a + b; }
%         double myscale(double x, double f)  { return x * f; }
%       and compile it into a STATIC library with cmake;
%   (b) ngen.extension(header, NAME, dest, 'Library', staticlib, 'IncludeDir',
%       dir, 'Build', true) runs fromheader (byval) -> module -> gateway ->
%       external-lib CMake wiring -> ngen.build;
%   (c) addmodule the built module and CALL the generated builtins:
%         myadd(int32(2), int32(3))  == 5
%         myscale(2.0, 3.0)          == 6.0
%
% Gated on toolchain availability: skips cleanly when cmake is absent or when
% ngen.build raises ngen:toolchainNotFound (Nelson import libs / Eigen
% headers absent).
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
NAME = 'byvalmod';
parent = ngen_bv_fwd([tempdir(), 'ngen_bvb_', createGUID()]);
loaded = false;

cmakeExe = ngen_bv_locate_cmake();
if isempty(cmakeExe)
  return % no cmake: skip cleanly
end

try
  mkdir(parent);

  % (a) Author the ordinary by-value C library. The header and the
  % implementation are the SAME plain C interface (no by-reference shim).
  extDir = [parent, '/ext'];
  mkdir(extDir);
  filewrite([extDir, '/myext_byval.h'], { ...
    'int myadd(int a, int b);', ...
    'double myscale(double x, double factor);' });
  filewrite([extDir, '/myext_byval.c'], { ...
    'int myadd(int a, int b)', ...
    '{', ...
    '    return a + b;', ...
    '}', ...
    'double myscale(double x, double factor)', ...
    '{', ...
    '    return x * factor;', ...
    '}' });
  filewrite([extDir, '/CMakeLists.txt'], { ...
    'cmake_minimum_required(VERSION 3.16)', ...
    'project(myextbyval C)', ...
    'add_library(myextbyval STATIC myext_byval.c)' });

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
  staticLib = ngen_bv_find_static_lib(extBuild);
  if isempty(staticLib)
    rmdir(parent, 's');
    return % fixture static library not produced: skip
  end

  % (b) Wrap the ordinary C library into a full builtin module and build it.
  dest = [parent, '/dest'];
  mkdir(dest);
  try
    r = ngen.extension([extDir, '/myext_byval.h'], NAME, dest, ...
      'Library', staticLib, 'IncludeDir', extDir, 'Build', true);
  catch ex
    if startsWith(ex.identifier, 'ngen:toolchainNotFound')
      rmdir(parent, 's');
      return % Nelson SDK absent: skip cleanly
    end
    rethrow(ex);
  end

  % fromheader reads the C header as the ordinary by-value ABI.
  for k = 1:numel(r.descriptors)
    assert_isequal(r.descriptors(k).CALLING, 'byval');
  end

  assert_istrue(iscell(r.artifacts));
  assert_isequal(numel(r.artifacts), 1);
  gatewayLib = ngen_bv_fwd(r.artifacts{1});
  assert_istrue(isfile(gatewayLib));
  assert_istrue(isfile([r.module, '/external_libs.json']));

  % (c) Load the freshly built module and call the builtins for real. This runs
  % the plain by-value symbols from the linked static library.
  addmodule(r.module, NAME);
  loaded = true;

  R = myadd(int32(2), int32(3));
  assert_isequal(class(R), 'int32');
  assert_isequal(double(R), 5);

  S = myscale(2.0, 3.0);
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
function p = ngen_bv_fwd(p)
  p = strrep(p, '\', '/');
end
%=============================================================================
function exe = ngen_bv_locate_cmake()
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
function lib = ngen_bv_find_static_lib(buildDir)
  buildDir = strrep(buildDir, '\', '/');
  candidates = { ...
    [buildDir, '/Release/myextbyval.lib'], ...
    [buildDir, '/myextbyval.lib'], ...
    [buildDir, '/libmyextbyval.a'], ...
    [buildDir, '/Release/libmyextbyval.a'] };
  lib = '';
  for k = 1:numel(candidates)
    if isfile(candidates{k})
      lib = candidates{k};
      return
    end
  end
end
%=============================================================================
