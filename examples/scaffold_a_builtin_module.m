%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Scaffold a C++ builtin module with ngen.module, then fill its builtin/ layer
% with ngen.gateway-generated sources (no compilation).
%
% A 'builtin' module ships an empty C++ container (builtin/cpp, builtin/include,
% a CMakeLists.txt and an example build_gateway.m driver). You fill it by calling
% ngen.gateway with the module directory as DESTINATION: because the destination
% is a module layout, the wrappers land in builtin/cpp and builtin/include and
% Gateway.cpp is written for you. This demo only GENERATES (compiling would need
% a toolchain - see demo 9).
%=============================================================================
if ~ismodule('ngen')
  run([fileparts(mfilename('fullpathext')), '/../loader.m']);
end
%=============================================================================
disp('=== ngen demo: scaffold a builtin module and fill it with gateway ===');

NAME = 'mathbox';
parent = [tempdir(), createGUID()];
mkdir(parent);
try
  % Scaffold the empty builtin container.
  created = ngen.module(NAME, parent, 'Kind', 'builtin');
  disp(['Scaffolded builtin module at: ', created]);

  % Describe one builtin and generate it straight into the module layout.
  F = struct();
  F.NELSON_NAME = 'mathbox_add';
  F.NELSON_NAMESPACE = 'Mathbox';
  F.MODULE_NAME = NAME;
  F.SYMBOL = 'mathbox_add';
  F.LANGUAGE = 'c';
  F.CALLING = 'byval';
  F.VARIABLES = struct([]);
  F.VARIABLES(1).NAME = 'A';      F.VARIABLES(1).TYPE = 'int32'; F.VARIABLES(1).MODE = 'input';
  F.VARIABLES(2).NAME = 'B';      F.VARIABLES(2).TYPE = 'int32'; F.VARIABLES(2).MODE = 'input';
  F.VARIABLES(3).NAME = 'OUTPUT'; F.VARIABLES(3).TYPE = 'int32'; F.VARIABLES(3).MODE = 'output';

  ngen.gateway(F, created);

  % Show the filled builtin/ tree: the wrappers and Gateway.cpp now exist.
  disp('--- builtin/ layer after gateway ---');
  ngen_demo_show_tree([created, '/builtin']);

  disp('--- generated builtin/include/mathbox_addBuiltin.hpp ---');
  disp(fileread([created, '/builtin/include/mathbox_addBuiltin.hpp']));

  rmdir(parent, 's');
catch e
  if isdir(parent)
    try, rmdir(parent, 's'); catch, end
  end
  rethrow(e);
end
disp('=== demo done ===');
%=============================================================================
function ngen_demo_show_tree(root)
  root = strrep(root, '\', '/');
  rels = ngen_demo_walk(root, '');
  for k = 1:numel(rels)
    disp(['  ', rels{k}]);
  end
end
%=============================================================================
function rels = ngen_demo_walk(base, prefix)
  rels = {};
  here = base;
  if ~isempty(prefix)
    here = [base, '/', prefix];
  end
  entries = dir(here);
  for k = 1:numel(entries)
    nm = entries(k).name;
    if strcmp(nm, '.') || strcmp(nm, '..')
      continue;
    end
    if isempty(prefix)
      rel = nm;
    else
      rel = [prefix, '/', nm];
    end
    if entries(k).isdir
      rels = [rels, ngen_demo_walk(base, rel)];
    else
      rels = [rels, {rel}];
    end
  end
end
%=============================================================================
