%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Scaffold a pure-.m (macro) module with ngen.module, load it, call it, unload.
%
% A 'macro' module is a self-contained Nelson module written entirely in .m:
% module.json, loader.m, etc/{startup,finish}.m, a sample functions/<name>_version.m,
% tests and help stubs. This demo scaffolds one, loads it with its own loader.m,
% calls the generated sample function, then unloads and removes it.
%=============================================================================
if ~ismodule('ngen')
  run([fileparts(mfilename('fullpathext')), '/../loader.m']);
end
%=============================================================================
disp('=== ngen demo: scaffold and run a macro module ===');

NAME = 'greetings';
parent = [tempdir(), createGUID()];
mkdir(parent);
loaded = false;
try
  % Scaffold the macro module under parent/.
  created = ngen.module(NAME, parent, 'Kind', 'macro', ...
    'Author', 'ngen demo', 'Description', 'A tiny demo macro module.', ...
    'Version', '1.2.3');
  disp(['Scaffolded module at: ', created]);

  % Show the generated tree.
  disp('--- module tree ---');
  ngen_demo_show_tree(created);

  % Load the module with its own loader.m, exactly as a user would.
  run([created, '/loader.m']);
  loaded = true;
  disp(['ismodule(''', NAME, '''): ', mat2str(ismodule(NAME))]);

  % Call the generated sample function greetings_version() -> the module version.
  v = greetings_version();
  disp(['greetings_version() returned: ', v]);

  % Unload the module.
  removemodule(NAME);
  loaded = false;

  rmdir(parent, 's');
catch e
  if loaded
    try, removemodule(NAME); catch, end
  end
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
