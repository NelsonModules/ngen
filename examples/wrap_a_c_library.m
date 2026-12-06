%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Wrap a real C library into a builtin module and call it, end to end, with ngen.extension.
%
% This is the capstone: it wraps a whole native C library into a full Nelson
% builtin module and calls it for real. The pipeline (fromheader -> module ->
% gateway -> external-library CMake wiring -> build) runs in ONE ngen.extension
% call with 'Build', true.
%
%   (a) compile the tiny fixture library examples/fixtures/adder.c into a STATIC
%       library with cmake;
%   (b) ngen.extension('adder.h', 'adderdemo', dest, 'Library', lib,
%       'IncludeDir', inc, 'Build', true);
%   (c) load the freshly built module and call adder_add for real.
%
% This demo needs a C/C++ toolchain (cmake + the Nelson import libraries). It is
% GATED: when the toolchain is absent it prints a clear "skipped" message and
% returns early, so it is safe to run anywhere.
%=============================================================================
if ~ismodule('ngen')
  run([fileparts(mfilename('fullpathext')), '/../loader.m']);
end
%=============================================================================
disp('=== ngen demo (toolchain): bind a real C library with ngen.extension ===');

% --- Gate 1: is cmake available? --------------------------------------------
cmakeExe = ngen_demo_locate_cmake();
if isempty(cmakeExe)
  disp('skipped: no toolchain (cmake not found on PATH).');
  return
end

thisdir = strrep(fileparts(mfilename('fullpathext')), '\', '/');
fixtures = [thisdir, '/fixtures'];
NAME = 'adderdemo';
root = strrep([tempdir(), createGUID()], '\', '/');
loaded = false;
try
  mkdir(root);

  % (a) Copy the fixture sources and compile a STATIC library with cmake.
  extDir = [root, '/ext'];
  mkdir(extDir);
  copyfile([fixtures, '/adder.h'], [extDir, '/adder.h']);
  copyfile([fixtures, '/adder.c'], [extDir, '/adder.c']);
  filewrite([extDir, '/CMakeLists.txt'], { ...
    'cmake_minimum_required(VERSION 3.16)', ...
    'project(adderfixture C)', ...
    'add_library(adderfixture STATIC adder.c)' });

  extBuild = [extDir, '/build'];
  cfg = ['"', cmakeExe, '" -S "', extDir, '" -B "', extBuild, '"'];
  if ispc()
    cfg = [cfg, ' -A x64'];
  end
  [s1, ~] = system(cfg);
  if s1 ~= 0
    disp('skipped: cmake could not configure the fixture library.');
    rmdir(root, 's');
    return
  end
  [s2, ~] = system(['"', cmakeExe, '" --build "', extBuild, '" --config Release']);
  if s2 ~= 0
    disp('skipped: cmake could not build the fixture library.');
    rmdir(root, 's');
    return
  end
  staticLib = ngen_demo_find_static_lib(extBuild);
  if isempty(staticLib)
    disp('skipped: fixture static library was not produced.');
    rmdir(root, 's');
    return
  end
  disp(['Built fixture static library: ', staticLib]);

  % (b) Wrap the C library into a full builtin module and build it. Guard on the
  % Nelson SDK: ngen.build raises ngen:toolchainNotFound if absent.
  dest = [root, '/dest'];
  mkdir(dest);
  try
    r = ngen.extension([extDir, '/adder.h'], NAME, dest, ...
      'Library', staticLib, 'IncludeDir', extDir, 'Build', true);
  catch ex
    if strcmp(ex.identifier, 'ngen:toolchainNotFound')
      disp('skipped: Nelson SDK import libraries not available for the build.');
      rmdir(root, 's');
      return
    end
    rethrow(ex);
  end
  disp(['Built gateway library: ', r.artifacts{1}]);

  % (c) Load the freshly built module and call the bound builtin for real.
  addmodule(r.module, NAME);
  loaded = true;
  result = adder_add(int32(2), int32(3));
  disp(['adder_add(int32(2), int32(3)) = ', mat2str(result)]);
  assert(isequal(double(result), 5), 'adder_add did not return 5');
  disp('Assertion passed: the linked native C function ran.');

  removemodule(NAME);
  loaded = false;
  rmdir(root, 's');
catch e
  if loaded
    try, removemodule(NAME); catch, end
  end
  if isdir(root)
    try, rmdir(root, 's'); catch, end
  end
  rethrow(e);
end
disp('=== demo done ===');
%=============================================================================
function exe = ngen_demo_locate_cmake()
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
function lib = ngen_demo_find_static_lib(buildDir)
  buildDir = strrep(buildDir, '\', '/');
  candidates = { ...
    [buildDir, '/Release/adderfixture.lib'], ...
    [buildDir, '/adderfixture.lib'], ...
    [buildDir, '/libadderfixture.a'], ...
    [buildDir, '/Release/libadderfixture.a'] };
  lib = '';
  for k = 1:numel(candidates)
    if isfile(candidates{k})
      lib = candidates{k};
      return
    end
  end
end
%=============================================================================
