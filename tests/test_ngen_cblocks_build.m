%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Tier-2 functional test for ngen.cblocks: the WOW proof that a native C
% function runs INSIDE an nflow simulation. It:
%   (a) authors a tiny C library  double dbl(double x) { return 2 * x; }  and a
%       header, then compiles it into a STATIC library with cmake;
%   (b) ngen.cblocks(header, NAME, dest, 'Library', staticLib, 'IncludeDir',
%       inc, 'Build', true) generates + compiles a plugin whose 'dbl' block
%       calls the linked native function;
%   (c) runs a one-block diagram  constant(3) -> dbl -> toWorkspace  in a child
%       engine and asserts the output is 6 (= 2 * 3).
%
% Gated on toolchain availability: no cmake, or ngen.build raising
% ngen:toolchainNotFound (the nflow_blocks import library is absent),
% skips cleanly. SHORT tempdir() paths are used (deep paths hit MAX_PATH).
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
NAME = 'cbdbl';
cmakeExe = ngen_cb_locate_cmake();
if isempty(cmakeExe)
  return % no toolchain: skip cleanly
end
parent = ngen_fwd([tempdir(), 'ngen_cb_', createGUID()]);
try
  mkdir(parent);

  % (a) Author and compile a tiny STATIC C library.
  extDir = [parent, '/ext'];
  mkdir(extDir);
  filewrite([extDir, '/dbl.h'], { ...
    '#ifndef DBL_H', '#define DBL_H', 'double dbl(double x);', '#endif' });
  filewrite([extDir, '/dbl.c'], {'double dbl(double x) { return 2.0 * x; }'});
  filewrite([extDir, '/CMakeLists.txt'], { ...
    'cmake_minimum_required(VERSION 3.16)', ...
    'project(dblfixture C)', ...
    'add_library(dblfixture STATIC dbl.c)' });
  extBuild = [extDir, '/build'];
  cfg = ['"', cmakeExe, '" -S "', extDir, '" -B "', extBuild, '"'];
  if ispc()
    cfg = [cfg, ' -A x64'];
  end
  [s1, ~] = system(cfg);
  if s1 ~= 0
    rmdir(parent, 's'); return % cmake cannot configure: skip
  end
  [s2, ~] = system(['"', cmakeExe, '" --build "', extBuild, '" --config Release']);
  if s2 ~= 0
    rmdir(parent, 's'); return % cmake cannot build: skip
  end
  staticLib = ngen_cb_find_static_lib(extBuild);
  if isempty(staticLib)
    rmdir(parent, 's'); return % static lib not produced: skip
  end

  % (b) Generate the plugin whose 'dbl' block calls the native function, and
  % compile it. ngen.build raises ngen:toolchainNotFound if the SDK is
  % absent -> skip cleanly.
  dest = [parent, '/dest'];
  mkdir(dest);
  try
    res = ngen.cblocks([extDir, '/dbl.h'], NAME, dest, ...
      'Library', staticLib, 'IncludeDir', extDir, 'Build', true);
  catch ex
    if startsWith(ex.identifier, 'ngen:toolchainNotFound')
      rmdir(parent, 's'); return
    end
    rethrow(ex);
  end
  assert_istrue(iscell(res.artifacts));
  assert_isequal(numel(res.artifacts), 1);
  nativeLib = ngen_fwd(res.artifacts{1});
  assert_istrue(isfile(nativeLib));
  assert_istrue(any(strcmp(res.blocks, 'dbl')));

  % (c) Run  constant(3) -> dbl -> toWorkspace  in a CHILD nelson process and
  % assert the native C function produced 2 * 3 = 6. The child registers the
  % library folder with NFlow.addlibrarypath before calling sim.
  resultFile = [parent, '/dbl_result.txt'];
  childScript = [parent, '/run_dbl_sim.m'];
  ngen_cb_write_child_sim(childScript, resultFile, dest);

  root = ngen_fwd(nelsonroot());
  exe = [root, '/bin/x64/nelson-cli.exe'];
  if ~isfile(exe)
    exe = [root, '/bin/x64/nelson-cli'];
  end
  ngen_cb_run(['"', exe, '" --nogui --quiet --file "', childScript, '"'], 'child simulation');

  assert_istrue(isfile(resultFile));
  value = str2double(fileread(resultFile));
  assert_istrue(abs(value - 6.0) < 1e-6);

  rmdir(parent, 's');
catch ex
  if isdir(parent)
    rmdir(parent, 's');
  end
  rethrow(ex);
end
%=============================================================================
function p = ngen_fwd(p)
  p = strrep(p, '\', '/');
end
%=============================================================================
function exe = ngen_cb_locate_cmake()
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
function lib = ngen_cb_find_static_lib(buildDir)
  buildDir = strrep(buildDir, '\', '/');
  candidates = { ...
    [buildDir, '/Release/dblfixture.lib'], ...
    [buildDir, '/dblfixture.lib'], ...
    [buildDir, '/libdblfixture.a'], ...
    [buildDir, '/Release/libdblfixture.a'] };
  lib = '';
  for k = 1:numel(candidates)
    if isfile(candidates{k})
      lib = candidates{k};
      return
    end
  end
end
%=============================================================================
function ngen_cb_run(cmd, label)
  [st, out] = system(cmd);
  if st ~= 0
    error('ngen:buildStepFailed', '%s failed (status %d):\n%s', label, st, out);
  end
end
%=============================================================================
function ngen_cb_write_child_sim(scriptPath, resultFile, libraryPath)
  lines = { ...
    ['NFlow.addlibrarypath(''', libraryPath, ''');'], ...
    'blocks = { ...', ...
    '  struct(''id'', ''c'', ''type'', ''constant'', ''inputs'', 0, ''outputs'', 1, ''params'', struct(''Value'', 3)), ...', ...
    '  struct(''id'', ''d'', ''type'', ''dbl'', ''inputs'', 1, ''outputs'', 1, ''params'', struct()), ...', ...
    '  struct(''id'', ''tw'', ''type'', ''toWorkspace'', ''inputs'', 1, ''outputs'', 0, ''params'', struct(''VariableName'', ''yout'')) };', ...
    'conns = { ...', ...
    '  struct(''from'', ''c'', ''to'', ''d'', ''fromIndex'', 0, ''toIndex'', 0), ...', ...
    '  struct(''from'', ''d'', ''to'', ''tw'', ''fromIndex'', 0, ''toIndex'', 0) };', ...
    'doc = struct(''blocks'', {blocks}, ''connections'', {conns}, ''runtime'', 0.5, ''sampleTime'', 0.1);', ...
    'nfile = [tempdir(), ''ngen_cb_dbl_diagram.nflow''];', ...
    'fid = fopen(nfile, ''w''); fwrite(fid, jsonencode(doc)); fclose(fid);', ...
    'out = sim(nfile);', ...
    'v = out.yout;', ...
    'if isstruct(v), v = v.signals.values; end', ...
    'v = v(:);', ...
    ['filewrite(''', resultFile, ''', num2str(v(end)));'] };
  filewrite(scriptPath, lines);
end
%=============================================================================
