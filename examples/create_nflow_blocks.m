%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Scaffold a multi-block nflow plugin from a spec with ngen.blocklib.
%
% An nflow block plugin library is NOT a classic Nelson module: it is a shared
% library loaded at runtime by nflow. ngen.blocklib scaffolds the whole tree
% (library.json manifest, one NAME.cpp implementing every block handler, an SVG
% icon per block, a blocks.js renderer stub and a CMakeLists.txt). With the
% 'Blocks' option you describe several blocks at once; a block that carries a
% 'formula' gets both its simulation handler and its C codegen template written
% from that expression. This demo only GENERATES (compiling needs a toolchain).
%=============================================================================
if ~ismodule('ngen')
  run([fileparts(mfilename('fullpathext')), '/../loader.m']);
end
%=============================================================================
disp('=== ngen demo: multi-block nflow plugin from a spec ===');

NAME = 'demoblocks';
parent = [tempdir(), createGUID()];
mkdir(parent);
try
  % A 2-block spec: an algebraic 'scale' driven by a formula, and a stateful
  % 'accum' accumulator (state holds the previous output).
  spec = struct('type', {}, 'label', {}, 'inputs', {}, 'outputs', {}, ...
                'params', {}, 'phases', {}, 'formula', {}, 'state', {});
  spec(1).type = 'scale';  spec(1).label = 'Scale';
  spec(1).inputs = 1; spec(1).outputs = 1;
  spec(1).params = struct('gain', 2);
  spec(1).phases = {'ALGEBRAIC'};
  spec(1).formula = 'gain * in0';    % output = gain * input
  spec(1).state = [];
  spec(2).type = 'accum'; spec(2).label = 'Accumulator';
  spec(2).inputs = 1; spec(2).outputs = 1;
  spec(2).params = struct();
  spec(2).phases = {'INIT', 'OUTPUT'};
  spec(2).formula = 'acc + in0';     % running sum
  spec(2).state = struct('name', 'acc', 'init', 0);

  created = ngen.blocklib(NAME, parent, 'Blocks', spec);
  disp(['Scaffolded plugin at: ', created]);

  % Show the manifest: it lists every block with its ports, params and phases.
  disp('--- library.json ---');
  disp(fileread([created, '/library.json']));

  % ngen.doctor validates the manifest against the nflow block-library schema.
  r = ngen.doctor(created);
  disp(['ngen.doctor ok: ', mat2str(r.ok)]);

  rmdir(parent, 's');
catch e
  if isdir(parent)
    try, rmdir(parent, 's'); catch, end
  end
  rethrow(e);
end
disp('=== demo done ===');
%=============================================================================
