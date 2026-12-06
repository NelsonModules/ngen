%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Evolve a module: add a function with ngen.addmacro, then ngen.rename it.
%
% ngen does not only CREATE modules; it can also evolve an existing one.
% ngen.addmacro adds a new .m function skeleton under functions/. ngen.rename
% moves the module directory and rewrites every internal reference (module.json,
% loader.m, etc/startup.m, etc/finish.m, ...) so the module keeps loading under
% the new name. This demo scaffolds a module, adds a function, then renames it,
% printing the tree at each step.
%=============================================================================
if ~ismodule('ngen')
  run([fileparts(mfilename('fullpathext')), '/../loader.m']);
end
%=============================================================================
disp('=== ngen demo: module lifecycle (addmacro + rename) ===');

parent = [tempdir(), createGUID()];
mkdir(parent);
try
  % (1) Scaffold a macro module.
  created = ngen.module('toolkit', parent, 'Kind', 'macro');
  disp('--- (1) after ngen.module(''toolkit'') ---');
  ngen_demo_list_functions(created);

  % (2) Add a new function skeleton.
  added = ngen.addmacro(created, 'do_something');
  disp(['--- (2) after ngen.addmacro -> ', strrep(added, [strrep(created, '\', '/'), '/'], ''), ' ---']);
  ngen_demo_list_functions(created);

  % (3) Rename the module: the directory moves and every reference is rewritten.
  renamed = ngen.rename(created, 'gadgets');
  disp(['--- (3) after ngen.rename to ''gadgets'' -> ', renamed, ' ---']);
  ngen_demo_list_functions(renamed);
  disp('loader.m now references the new name:');
  disp(['  ', ngen_demo_first_nonempty(fileread([renamed, '/loader.m']))]);

  rmdir(parent, 's');
catch e
  if isdir(parent)
    try, rmdir(parent, 's'); catch, end
  end
  rethrow(e);
end
disp('=== demo done ===');
%=============================================================================
function ngen_demo_list_functions(moduleDir)
  moduleDir = strrep(moduleDir, '\', '/');
  rels = ngen_demo_walk([moduleDir, '/functions'], '');
  disp('  functions/:');
  for k = 1:numel(rels)
    disp(['    ', rels{k}]);
  end
end
%=============================================================================
function s = ngen_demo_first_nonempty(txt)
  lines = strsplit(txt, char(10));
  s = '';
  for k = 1:numel(lines)
    t = strtrim(lines{k});
    if ~isempty(t) && ~startsWith(t, '%')
      s = t;
      return;
    end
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
