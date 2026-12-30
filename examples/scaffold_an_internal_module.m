%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Preview the build wiring ngen.coremodule (DryRun) would apply for an INTERNAL
% Nelson module, WITHOUT touching a real Nelson tree.
%
% Unlike ngen.module (a self-contained external module), ngen.coremodule creates
% a module that lives inside the Nelson source tree and wires it into Nelson's
% four authoritative build files. To keep this demo self-contained and harmless,
% we build a throwaway Nelson-like tree that holds only those four wiring files
% (copied from the running Nelson, exactly as the coremodule tests do), then run
% coremodule with 'DryRun', true so it writes NOTHING and just returns the plan.
%=============================================================================
if ~ismodule('ngen')
  run([fileparts(mfilename('fullpathext')), '/../loader.m']);
end
%=============================================================================
disp('=== ngen demo: coremodule wiring plan (DryRun) ===');

% An installed Nelson has no sources to copy.
if ~isfile([nelsonroot(), '/modules/CMakeLists.txt'])
  disp('Nelson source tree required: demo not run.');
  return
end
%=============================================================================
NAME = 'demoint';
sandbox = [tempdir(), createGUID()];
try
  % Build a minimal Nelson-like tree: just the four files coremodule edits.
  mkdir(sandbox);
  mkdir([sandbox, '/modules']);
  mkdir([sandbox, '/CMake']);
  refRoot = nelsonroot();
  copyfile([refRoot, '/modules/CMakeLists.txt'],   [sandbox, '/modules/CMakeLists.txt']);
  copyfile([refRoot, '/CMake/OptionsConfig.cmake'], [sandbox, '/CMake/OptionsConfig.cmake']);
  copyfile([refRoot, '/modules/modules.m.in'],     [sandbox, '/modules/modules.m.in']);
  copyfile([refRoot, '/modules/modules.iss'],      [sandbox, '/modules/modules.iss']);

  % DryRun: return the module-tree paths that WOULD be created; write nothing.
  planned = ngen.coremodule(NAME, sandbox, 'Kind', 'builtin', 'Core', false, 'DryRun', true);
  disp(['Planned paths for internal builtin module ''', NAME, ''':']);
  for k = 1:numel(planned)
    disp(['  ', strrep(planned{k}, [strrep(sandbox, '\', '/'), '/'], '')]);
  end

  % Confirm the DryRun truly wrote nothing.
  disp(['Module directory created on disk? ', mat2str(isdir([sandbox, '/modules/', NAME]))]);

  rmdir(sandbox, 's');
catch e
  if isdir(sandbox)
    try, rmdir(sandbox, 's'); catch, end
  end
  rethrow(e);
end
disp('=== demo done ===');
%=============================================================================
