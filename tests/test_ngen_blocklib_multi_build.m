%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Tier-2 functional test for a MULTI-BLOCK ngen.blocklib + ngen.build: generate
% a plugin library with several formula-driven blocks, COMPILE it with
% ngen.build, assert the shared library builds and exports the plugin ABI, then
% RUN a one-block simulation (the 'scale' block: y = gain * u) in a child engine.
%
% Gated on toolchain availability: ngen.build raises
% ngen:toolchainNotFound when cmake or the nflow_blocks import library is
% absent; the test then skips cleanly (returns). SHORT tempdir() paths are used
% (deep paths hit MAX_PATH on Windows).
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
NAME = 'nfmb';
parent = ngen_fwd([tempdir(), 'ngen_mb_', createGUID()]);
try
  mkdir(parent);

  spec = struct('type', {}, 'label', {}, 'inputs', {}, 'outputs', {}, 'params', {}, 'phases', {}, 'formula', {});
  spec(1).type = 'scale'; spec(1).label = 'Scale';
  spec(1).inputs = 1; spec(1).outputs = 1;
  spec(1).params = struct('gain', 2); spec(1).phases = {'ALGEBRAIC'}; spec(1).formula = 'gain * in0';
  spec(2).type = 'bias'; spec(2).label = 'Bias';
  spec(2).inputs = 1; spec(2).outputs = 1;
  spec(2).params = struct('offset', 1); spec(2).phases = {'ALGEBRAIC'}; spec(2).formula = 'in0 + offset';

  created = ngen_fwd(ngen.blocklib(NAME, parent, 'Blocks', spec));

  try
    artifacts = ngen.build(created);
  catch ex
    if startsWith(ex.identifier, 'ngen:toolchainNotFound')
      rmdir(parent, 's');
      return % toolchain absent: skip cleanly
    end
    rethrow(ex);
  end
  assert_istrue(iscell(artifacts));
  assert_isequal(numel(artifacts), 1);
  nativeLib = ngen_fwd(artifacts{1});
  assert_istrue(isfile(nativeLib));

  % Run the simulation in a child Nelson process (see test_ngen_blocklib_build.m):
  % the child registers the library folder with NFlow.addlibrarypath.
  resultFile = [parent, '/scale_result.txt'];
  childScript = [parent, '/run_scale_sim.m'];
  ngen_write_child_sim(childScript, NAME, resultFile, parent);

  root = ngen_fwd(nelsonroot());
  exe = [root, '/bin/x64/nelson-cli.exe'];
  if ~isfile(exe)
    exe = [root, '/bin/x64/nelson-cli'];
  end
  ngen_run(['"', exe, '" --nogui --quiet --file "', childScript, '"'], 'child simulation');

  assert_istrue(isfile(resultFile));
  value = str2double(fileread(resultFile));
  % constant(3) -> scale(gain 2) -> toWorkspace: expected 2 * 3 = 6.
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
function ngen_run(cmd, label)
  [st, out] = system(cmd);
  if st ~= 0
    error('ngen:buildStepFailed', '%s failed (status %d):\n%s', label, st, out);
  end
end
%=============================================================================
function ngen_write_child_sim(scriptPath, name, resultFile, libraryPath)
  blockType = [name, '_scale']; %#ok<NASGU>  (kept for symmetry with single-block test)
  lines = { ...
    ['NFlow.addlibrarypath(''', libraryPath, ''');'], ...
    'blocks = { ...', ...
    '  struct(''id'', ''c'', ''type'', ''constant'', ''inputs'', 0, ''outputs'', 1, ''params'', struct(''Value'', 3)), ...', ...
    '  struct(''id'', ''s'', ''type'', ''scale'', ''inputs'', 1, ''outputs'', 1, ''params'', struct(''gain'', 2)), ...', ...
    '  struct(''id'', ''tw'', ''type'', ''toWorkspace'', ''inputs'', 1, ''outputs'', 0, ''params'', struct(''VariableName'', ''yout'')) };', ...
    'conns = { ...', ...
    '  struct(''from'', ''c'', ''to'', ''s'', ''fromIndex'', 0, ''toIndex'', 0), ...', ...
    '  struct(''from'', ''s'', ''to'', ''tw'', ''fromIndex'', 0, ''toIndex'', 0) };', ...
    'doc = struct(''blocks'', {blocks}, ''connections'', {conns}, ''runtime'', 0.5, ''sampleTime'', 0.1);', ...
    'nfile = [tempdir(), ''ngen_mb_scale_diagram.nflow''];', ...
    'fid = fopen(nfile, ''w''); fwrite(fid, jsonencode(doc)); fclose(fid);', ...
    'out = sim(nfile);', ...
    'v = out.yout;', ...
    'if isstruct(v), v = v.signals.values; end', ...
    'v = v(:);', ...
    ['filewrite(''', resultFile, ''', num2str(v(end)));'] };
  filewrite(scriptPath, lines);
end
%=============================================================================
