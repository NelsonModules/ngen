%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Gated end-to-end build test for the flagship ngen.wrap verb: point it at a
% real C header + static library and get back a module that is generated, BUILT,
% LOADED and immediately callable - in ONE command.
%
%   (a) author a tiny external C library (wraprt.h + wraprt.c) exposing two
%       clean by-value functions and compile it into a STATIC library with cmake;
%   (b) ngen.wrap(header, 'Name','wraprt', 'Dest',tmp, 'Library',lib,
%       'IncludeDir',inc, 'Build',true) detects the C route, generates the
%       builtin module, wires the static library, builds it, loads it and reports
%       the doctor;
%   (c) CALL a bound builtin and assert the native code ran, and assert
%       result.doctor.ok is true and result.loaded is true.
%
% Gated on toolchain availability: skips cleanly when cmake is absent (cannot
% build the fixture static library) or when ngen.build raises
% ngen:toolchainNotFound (Nelson import libs / Eigen headers absent).
% SHORT tempdir() paths are used to stay well within the Windows path limit.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
NAME = 'wraprt';
parent = ngen_wrapb_fwd([tempdir(), 'ngwr_', createGUID()]);
loaded = false;

cmakeExe = ngen_wrapb_locate_cmake();
if isempty(cmakeExe)
  return % no cmake: skip cleanly
end

try
  mkdir(parent);

  % (a) Author + compile the external static library.
  extDir = [parent, '/ext'];
  mkdir(extDir);
  filewrite([extDir, '/wraprt.h'], { ...
    'int wraprt_add(int a, int b);', ...
    'double wraprt_scale(double x, double factor);' });
  filewrite([extDir, '/wraprt.c'], { ...
    'int wraprt_add(int a, int b)', ...
    '{', ...
    '    return a + b;', ...
    '}', ...
    'double wraprt_scale(double x, double factor)', ...
    '{', ...
    '    return x * factor;', ...
    '}' });
  filewrite([extDir, '/CMakeLists.txt'], { ...
    'cmake_minimum_required(VERSION 3.16)', ...
    'project(wraprt C)', ...
    'add_library(wraprt STATIC wraprt.c)' });

  extBuild = [extDir, '/build'];
  cfg = ['"', cmakeExe, '" -S "', extDir, '" -B "', extBuild, '"'];
  if ispc()
    cfg = [cfg, ' -A x64'];
  end
  [s1, ~] = system(cfg);
  if s1 ~= 0
    rmdir(parent, 's');
    return % cannot configure the fixture library: skip
  end
  [s2, ~] = system(['"', cmakeExe, '" --build "', extBuild, '" --config Release']);
  if s2 ~= 0
    rmdir(parent, 's');
    return % cannot build the fixture library: skip
  end
  staticLib = ngen_wrapb_find_static_lib(extBuild);
  if isempty(staticLib)
    rmdir(parent, 's');
    return % fixture static library not produced: skip
  end

  % (b) One command: detect -> generate -> build -> load.
  dest = [parent, '/dest'];
  mkdir(dest);
  try
    r = ngen.wrap([extDir, '/wraprt.h'], 'Name', NAME, 'Dest', dest, ...
      'Library', staticLib, 'IncludeDir', extDir, 'Build', true);
  catch ex
    if startsWith(ex.identifier, 'ngen:toolchainNotFound')
      rmdir(parent, 's');
      return % Nelson SDK absent: skip cleanly
    end
    rethrow(ex);
  end

  % The wrap result: C route, built, loaded, doctor ok.
  assert_isequal(r.kind, 'c');
  assert_istrue(isdir(r.module));
  assert_istrue(iscell(r.artifacts) && ~isempty(r.artifacts));
  assert_istrue(isfile(ngen_wrapb_fwd(r.artifacts{1})));
  assert_istrue(isstruct(r.doctor));
  assert_istrue(r.doctor.ok);
  assert_istrue(r.loaded);
  assert_istrue(ismodule(NAME));
  loaded = true;

  % (c) Call the bound builtins for real - the native symbols came from the
  % linked static library.
  R = wraprt_add(int32(2), int32(3));
  assert_isequal(class(R), 'int32');
  assert_isequal(double(R), 5);

  S = wraprt_scale(2.0, 3.0);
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
function p = ngen_wrapb_fwd(p)
  p = strrep(p, '\', '/');
end
%=============================================================================
function exe = ngen_wrapb_locate_cmake()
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
function lib = ngen_wrapb_find_static_lib(buildDir)
  buildDir = strrep(buildDir, '\', '/');
  candidates = { ...
    [buildDir, '/Release/wraprt.lib'], ...
    [buildDir, '/wraprt.lib'], ...
    [buildDir, '/libwraprt.a'], ...
    [buildDir, '/Release/libwraprt.a'] };
  lib = '';
  for k = 1:numel(candidates)
    if isfile(candidates{k})
      lib = candidates{k};
      return
    end
  end
end
%=============================================================================
