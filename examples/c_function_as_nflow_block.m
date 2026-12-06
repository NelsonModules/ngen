%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Turn a native C function into a draggable nflow simulation block with
% ngen.cblocks, then run it inside a diagram.
%
% This is the wow: a scalar C function becomes a block, is compiled into an
% nflow plugin, and runs for real inside a simulation.
%
%   (a) compile the fixture library examples/fixtures/mathblocks.c into a STATIC
%       library with cmake;
%   (b) ngen.cblocks('mathblocks.h', 'mathblocks', dest, 'Library', lib,
%       'IncludeDir', inc, 'Build', true) generates + compiles a block plugin
%       whose mb_double and mb_add blocks call the native C functions (the
%       pointer function mb_reset is skipped with a reason);
%   (c) run  constant(3) -> mb_double -> toWorkspace  in a child engine and
%       assert the native C function produced 6 (= 2 * 3).
%
% This demo needs a C/C++ toolchain (cmake + the Nelson import libraries). It is
% GATED: when the toolchain is absent it prints a clear "skipped" message and
% returns early, so it is safe to run anywhere.
%=============================================================================
if ~ismodule('ngen')
  run([fileparts(mfilename('fullpathext')), '/../loader.m']);
end
%=============================================================================
disp('=== ngen demo (toolchain): a C function becomes an nflow block ===');

cmakeExe = ngen_cbdemo_locate_cmake();
if isempty(cmakeExe)
  disp('skipped: no toolchain (cmake not found on PATH).');
  return
end

thisdir = strrep(fileparts(mfilename('fullpathext')), '\', '/');
fixtures = [thisdir, '/fixtures'];
NAME = 'mathblocks';
root = strrep([tempdir(), createGUID()], '\', '/');
try
  mkdir(root);

  % (a) Copy the fixture sources and compile a STATIC library with cmake.
  extDir = [root, '/ext'];
  mkdir(extDir);
  copyfile([fixtures, '/mathblocks.h'], [extDir, '/mathblocks.h']);
  copyfile([fixtures, '/mathblocks.c'], [extDir, '/mathblocks.c']);
  filewrite([extDir, '/CMakeLists.txt'], { ...
    'cmake_minimum_required(VERSION 3.16)', ...
    'project(mathblocksfixture C)', ...
    'add_library(mathblocksfixture STATIC mathblocks.c)' });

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
  staticLib = ngen_cbdemo_find_static_lib(extBuild);
  if isempty(staticLib)
    disp('skipped: fixture static library was not produced.');
    rmdir(root, 's');
    return
  end
  disp(['Built fixture static library: ', staticLib]);

  % (b) Turn the scalar C functions into nflow blocks and compile the plugin.
  % ngen.build raises ngen:toolchainNotFound if the Nelson SDK is absent.
  dest = [root, '/dest'];
  mkdir(dest);
  try
    res = ngen.cblocks([extDir, '/mathblocks.h'], NAME, dest, ...
      'Library', staticLib, 'IncludeDir', extDir, 'Build', true);
  catch ex
    if strcmp(ex.identifier, 'ngen:toolchainNotFound')
      disp('skipped: Nelson SDK import libraries not available for the build.');
      rmdir(root, 's');
      return
    end
    rethrow(ex);
  end
  disp(['Blocks created: ', strjoin(res.blocks, ', ')]);
  disp(['Skipped: ', res.skipped(1).function, ' -- ', res.skipped(1).reason]);
  disp(['Built plugin: ', res.artifacts{1}]);

  % (c) Run  constant(3) -> mb_double -> toWorkspace  in a child Nelson process
  % and check the native call. The child registers the library folder with
  % NFlow.addlibrarypath before calling sim.
  resultFile = [root, '/result.txt'];
  childScript = [root, '/run_sim.m'];
  ngen_cbdemo_write_child_sim(childScript, resultFile, dest);
  exe = [strrep(nelsonroot(), '\', '/'), '/bin/x64/nelson-cli.exe'];
  if ~isfile(exe)
    exe = [strrep(nelsonroot(), '\', '/'), '/bin/x64/nelson-cli'];
  end
  [sc, oc] = system(['"', exe, '" --nogui --quiet --file "', childScript, '"']);
  if sc ~= 0 || ~isfile(resultFile)
    disp(['skipped: the child simulation could not run.', char(10), oc]);
    rmdir(root, 's');
    return
  end
  value = str2double(fileread(resultFile));
  disp(['constant(3) -> mb_double -> toWorkspace = ', num2str(value)]);
  assert(abs(value - 6.0) < 1e-6, 'the native mb_double block did not output 6');
  disp('Assertion passed: the native C function ran inside the nflow simulation.');

  rmdir(root, 's');
catch e
  if isdir(root)
    try, rmdir(root, 's'); catch, end
  end
  rethrow(e);
end
disp('=== demo done ===');
%=============================================================================
function exe = ngen_cbdemo_locate_cmake()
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
function lib = ngen_cbdemo_find_static_lib(buildDir)
  buildDir = strrep(buildDir, '\', '/');
  candidates = { ...
    [buildDir, '/Release/mathblocksfixture.lib'], ...
    [buildDir, '/mathblocksfixture.lib'], ...
    [buildDir, '/libmathblocksfixture.a'], ...
    [buildDir, '/Release/libmathblocksfixture.a'] };
  lib = '';
  for k = 1:numel(candidates)
    if isfile(candidates{k})
      lib = candidates{k};
      return
    end
  end
end
%=============================================================================
function ngen_cbdemo_write_child_sim(scriptPath, resultFile, libraryPath)
  lines = { ...
    ['NFlow.addlibrarypath(''', libraryPath, ''');'], ...
    'blocks = { ...', ...
    '  struct(''id'', ''c'', ''type'', ''constant'', ''inputs'', 0, ''outputs'', 1, ''params'', struct(''Value'', 3)), ...', ...
    '  struct(''id'', ''d'', ''type'', ''mb_double'', ''inputs'', 1, ''outputs'', 1, ''params'', struct()), ...', ...
    '  struct(''id'', ''tw'', ''type'', ''toWorkspace'', ''inputs'', 1, ''outputs'', 0, ''params'', struct(''VariableName'', ''yout'')) };', ...
    'conns = { ...', ...
    '  struct(''from'', ''c'', ''to'', ''d'', ''fromIndex'', 0, ''toIndex'', 0), ...', ...
    '  struct(''from'', ''d'', ''to'', ''tw'', ''fromIndex'', 0, ''toIndex'', 0) };', ...
    'doc = struct(''blocks'', {blocks}, ''connections'', {conns}, ''runtime'', 0.5, ''sampleTime'', 0.1);', ...
    'nfile = [tempdir(), ''ngen_cbdemo_diagram.nflow''];', ...
    'fid = fopen(nfile, ''w''); fwrite(fid, jsonencode(doc)); fclose(fid);', ...
    'out = sim(nfile);', ...
    'v = out.yout;', ...
    'if isstruct(v), v = v.signals.values; end', ...
    'v = v(:);', ...
    ['filewrite(''', resultFile, ''', num2str(v(end)));'] };
  filewrite(scriptPath, lines);
end
%=============================================================================
