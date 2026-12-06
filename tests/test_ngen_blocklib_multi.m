%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Generate a multi-block nflow plugin library from a spec (including one block
% with a formula and one stateful accumulator), then assert the manifest, C++
% source, icons, blocks.js and codegen export are all consistent, and that
% ngen.doctor accepts the result against the nflow schema.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
NAME = 'multiblk';
destParent = strrep([tempdir(), 'test_ngen_multi_', createGUID()], '\', '/');
try
  mkdir(destParent);

  % A 3-block spec: an algebraic gain, a saturation using math functions, and a
  % stateful accumulator.
  spec = struct('type', {}, 'label', {}, 'inputs', {}, 'outputs', {}, 'params', {}, 'phases', {}, 'formula', {}, 'state', {});
  spec(1).type = 'scale';  spec(1).label = 'Scale';
  spec(1).inputs = 1; spec(1).outputs = 1;
  spec(1).params = struct('gain', 2); spec(1).phases = {'ALGEBRAIC'};
  spec(1).formula = 'gain * in0'; spec(1).state = [];
  spec(2).type = 'saturate'; spec(2).label = 'Saturate';
  spec(2).inputs = 1; spec(2).outputs = 1;
  spec(2).params = struct('lo', -1, 'hi', 1); spec(2).phases = {'ALGEBRAIC'};
  spec(2).formula = 'fmin(fmax(in0, lo), hi)'; spec(2).state = [];
  spec(3).type = 'accum'; spec(3).label = 'Accumulator';
  spec(3).inputs = 1; spec(3).outputs = 1;
  spec(3).params = struct(); spec(3).phases = {'INIT', 'OUTPUT'};
  spec(3).formula = 'acc + in0'; spec(3).state = struct('name', 'acc', 'init', 0);

  created = strrep(ngen.blocklib(NAME, destParent, 'Blocks', spec), '\', '/');
  assert_isequal(created, [destParent, '/', NAME]);

  % --- Expected plugin tree. --------------------------------------------------
  assert_istrue(isfile([created, '/library.json']));
  assert_istrue(isfile([created, '/', NAME, '.cpp']));
  assert_istrue(isfile([created, '/CMakeLists.txt']));
  assert_istrue(isfile([created, '/blocks.js']));
  assert_istrue(isdir([created, '/icons']));
  % NOT a classic Nelson module.
  assert_isfalse(isfile([created, '/module.json']));
  assert_isfalse(isfile([created, '/loader.m']));

  % --- library.json lists every block, native name, and icon refs. -----------
  lib = jsondecode([created, '/library.json'], '-file');
  assert_isequal(char(lib.native), NAME);
  types = {};
  for k = 1:numel(lib.blocks)
    types{end + 1} = char(lib.blocks(k).type);
  end
  assert_istrue(any(strcmp(types, 'scale')));
  assert_istrue(any(strcmp(types, 'saturate')));
  assert_istrue(any(strcmp(types, 'accum')));
  lib_txt = fileread([created, '/library.json']);
  assert_istrue(contains(lib_txt, '"icon": "icons/scale.svg"'));
  assert_istrue(contains(lib_txt, '"gain": 2'));

  % --- <NAME>.cpp implements AND registers each handler. ---------------------
  cpp = fileread([created, '/', NAME, '.cpp']);
  assert_istrue(contains(cpp, 'nfGetAbiVersion'));
  assert_istrue(contains(cpp, 'NF_PLUGIN_ABI_VERSION'));
  assert_istrue(contains(cpp, 'nfGetBlockHandlers'));
  for t = {'scale', 'saturate', 'accum'}
    assert_istrue(contains(cpp, ['handle_', t{1}]));       % handler defined
    assert_istrue(contains(cpp, ['{ "', t{1}, '", ', t{1}, 'Handler }'])); % registered
  end
  % Formula was compiled into the handler body.
  assert_istrue(contains(cpp, 'const double y = gain * in0;'));
  % Stateful accumulator uses the state scalar.
  assert_istrue(contains(cpp, 'BlockState& st = getState(ctx, b.nid);'));

  % --- Codegen export present for the formula blocks. ------------------------
  assert_istrue(contains(cpp, 'nfGetBlockCodegen'));
  assert_istrue(contains(cpp, 'kCodegenC_scale'));
  assert_istrue(contains(cpp, '{param:gain:2.0} * {in0}'));
  % Accumulator codegen declares state and updates it.
  assert_istrue(contains(cpp, '{state:acc}'));

  % --- Icons: one placeholder SVG per block. ---------------------------------
  assert_istrue(isfile([created, '/icons/scale.svg']));
  assert_istrue(isfile([created, '/icons/saturate.svg']));
  assert_istrue(isfile([created, '/icons/accum.svg']));
  svg = fileread([created, '/icons/scale.svg']);
  assert_istrue(contains(svg, '<svg'));

  % --- blocks.js: a renderer stub per block. ---------------------------------
  js = fileread([created, '/blocks.js']);
  assert_istrue(contains(js, 'export const blockDefinitions'));
  assert_istrue(contains(js, '''scale'''));
  assert_istrue(contains(js, '''saturate'''));
  assert_istrue(contains(js, '''accum'''));

  % --- doctor accepts the generated library against the nflow schema. --------
  r = ngen.doctor(created);
  assert_istrue(r.ok);
  assert_istrue(isempty(r.errors));

  % --- A JSON spec file is accepted too. -------------------------------------
  jsonFile = [destParent, '/spec.json'];
  filewrite(jsonFile, jsonencode(spec));
  created2 = strrep(ngen.blocklib('fromjson', destParent, 'Blocks', jsonFile), '\', '/');
  r2 = ngen.doctor(created2);
  assert_istrue(r2.ok);

  % --- No 'Blocks' keeps the unchanged single-Gain default. ------------------
  def = strrep(ngen.blocklib('defblk', destParent), '\', '/');
  assert_isfalse(isdir([def, '/icons']));
  def_lib = fileread([def, '/library.json']);
  assert_istrue(contains(def_lib, 'defblk_gain'));

  % --- An invalid formula is rejected before anything is written. ------------
  bad = struct('type', 'bad', 'formula', 'in0 + nope');
  msg = '';
  try
    ngen.blocklib('badblk', destParent, 'Blocks', bad);
  catch ex
    msg = ex.identifier;
  end
  assert_istrue(startsWith(msg, 'ngen:invalidFormula'));

  rmdir(destParent, 's');
catch ex
  if isdir(destParent)
    rmdir(destParent, 's');
  end
  rethrow(ex);
end
%=============================================================================
