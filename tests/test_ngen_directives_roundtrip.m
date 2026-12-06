%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% The reproducible SWIG-.i round trip: a C header with an ambiguous 'double* out'
% parameter is a TODO-heavy DRAFT; a small directives file (mode + dimensions)
% turns it into CLEAN, gateway-valid descriptors, and ngen.extension threads the
% directives through to generate compilable sources - and, when a toolchain is
% present, a module that loads and computes the right answer.
%
% Part A (no toolchain): directed header -> 0-TODO descriptors -> generated
% builtin/gateway sources. Part B (gated on cmake + the Nelson SDK): compile the
% external library, build the generated module, load it and call the builtin.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
NAME = 'directedmod';
parent = strrep([tempdir(), 'ngen_drt_', createGUID()], '\', '/');
loaded = false;
try
  mkdir(parent);
  extDir = [parent, '/ext'];
  mkdir(extDir);

  % An ordinary by-value C function whose result is written through a pointer:
  % 'out' is the classic ambiguous 'T* out' (in / out / in-out).
  header = [extDir, '/addup.h'];
  filewrite(header, {'void addup(double a, double b, double* out);'});
  filewrite([extDir, '/addup.c'], { ...
    '#include "addup.h"', ...
    'void addup(double a, double b, double* out)', ...
    '{', ...
    '    *out = a + b;', ...
    '}' });

  % The directives file resolves the ambiguity declaratively: 'out' is an OUTPUT
  % scalar (a 1-by-1 array).
  dv = struct();
  dv.mode = struct('addup', struct('out', 'output'));
  dv.dimensions = struct('addup', struct('out', struct('m', 1, 'n', 1)));
  dirFile = [parent, '/directives.json'];
  filewrite(dirFile, jsonencode(dv));

  % --- Baseline draft is ambiguous; the directed draft is CLEAN. -------------
  D0 = ngen.fromheader(header, 'Module', NAME);
  assert_istrue(D0(1).TODO_COUNT >= 1);
  Ddir = ngen.fromheader(header, 'Module', NAME, 'Directives', dirFile);
  assert_isequal(Ddir(1).TODO_COUNT, 0);
  vo = drt_var(Ddir(1), 'out');
  assert_isequal(vo.MODE, 'output');
  assert_isequal(vo.TYPE, 'double_array');

  % --- Part A: generate sources (no toolchain). ------------------------------
  destA = [parent, '/destA'];
  mkdir(destA);
  rA = ngen.extension(header, NAME, destA, 'IncludeDir', extDir, 'Directives', dirFile);
  for k = 1:numel(rA.descriptors)
    assert_isequal(rA.descriptors(k).TODO_COUNT, 0);
  end
  assert_istrue(isfile([rA.module, '/builtin/cpp/addupBuiltin.cpp']));
  assert_istrue(isfile([rA.module, '/builtin/cpp/Gateway.cpp']));

  % --- Part B: gated full build + load + call. -------------------------------
  cmakeExe = drt_locate_cmake();
  if isempty(cmakeExe)
    rmdir(parent, 's');
    return % no cmake: Part A is the proof, skip the build cleanly
  end

  filewrite([extDir, '/CMakeLists.txt'], { ...
    'cmake_minimum_required(VERSION 3.16)', ...
    'project(addup C)', ...
    'add_library(addup STATIC addup.c)' });
  extBuild = [extDir, '/build'];
  cfg = ['"', cmakeExe, '" -S "', extDir, '" -B "', extBuild, '"'];
  if ispc()
    cfg = [cfg, ' -A x64'];
  end
  [s1, ~] = system(cfg);
  if s1 ~= 0
    rmdir(parent, 's');
    return
  end
  [s2, ~] = system(['"', cmakeExe, '" --build "', extBuild, '" --config Release']);
  if s2 ~= 0
    rmdir(parent, 's');
    return
  end
  staticLib = drt_find_static_lib(extBuild);
  if isempty(staticLib)
    rmdir(parent, 's');
    return
  end

  destB = [parent, '/destB'];
  mkdir(destB);
  try
    r = ngen.extension(header, NAME, destB, 'Library', staticLib, ...
      'IncludeDir', extDir, 'Directives', dirFile, 'Build', true);
  catch ex
    if startsWith(ex.identifier, 'ngen:toolchainNotFound')
      rmdir(parent, 's');
      return % Nelson SDK absent: skip cleanly
    end
    rethrow(ex);
  end

  assert_istrue(iscell(r.artifacts));
  assert_isequal(numel(r.artifacts), 1);
  assert_istrue(isfile(strrep(r.artifacts{1}, '\', '/')));

  addmodule(r.module, NAME);
  loaded = true;
  R = addup(2.0, 3.0);
  assert_isequal(R, 5.0);
  removemodule(NAME);
  loaded = false;

  rmdir(parent, 's');
catch ex
  if loaded
    try, removemodule(NAME); catch, end
  end
  if isdir(parent)
    try, rmdir(parent, 's'); catch, end
  end
  rethrow(ex);
end
%=============================================================================
function v = drt_var(f, name)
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
function exe = drt_locate_cmake()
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
function lib = drt_find_static_lib(buildDir)
  buildDir = strrep(buildDir, '\', '/');
  candidates = { ...
    [buildDir, '/Release/addup.lib'], ...
    [buildDir, '/addup.lib'], ...
    [buildDir, '/libaddup.a'], ...
    [buildDir, '/Release/libaddup.a'] };
  lib = '';
  for k = 1:numel(candidates)
    if isfile(candidates{k})
      lib = candidates{k};
      return
    end
  end
end
%=============================================================================
