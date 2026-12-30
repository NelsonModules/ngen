%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
skip_testsuite(~isfile([nelsonroot(), '/modules/CMakeLists.txt']), 'Nelson source tree required');
%=============================================================================
sandbox = ngen_build_sandbox();
try
  % Invalid NAME -> ngen:invalidName.
  assert_istrue(startsWith(ngen_error_id(@() ngen.coremodule('1bad', sandbox)), 'ngen:invalidName'));
  assert_istrue(startsWith(ngen_error_id(@() ngen.coremodule('bad-name', sandbox)), 'ngen:invalidName'));
  % NELSON_ROOT is not a Nelson tree -> ngen:notANelsonTree.
  notATree = [tempdir(), 'ngen_not_a_tree_', createGUID()];
  mkdir(notATree);
  assert_istrue(startsWith(ngen_error_id(@() ngen.coremodule('demoint', notATree)), 'ngen:notANelsonTree'));
  rmdir(notATree, 's');
  % A missing directory is also not a Nelson tree.
  assert_istrue(startsWith(ngen_error_id(@() ngen.coremodule('demoint', [tempdir(), 'ngen_missing_', createGUID()])), 'ngen:notANelsonTree'));
  % NAME already wired (a real core module present in modules.m.in but with no
  % module directory in the sandbox) -> ngen:alreadyWired. 'string' is a stable
  % foundational core module (unlike an extractable one such as 'mocking').
  assert_istrue(startsWith(ngen_error_id(@() ngen.coremodule('string', sandbox)), 'ngen:alreadyWired'));
  rmdir(sandbox, 's');
catch ex
  if isdir(sandbox)
    rmdir(sandbox, 's');
  end
  rethrow(ex);
end
%=============================================================================
function id = ngen_error_id(fh)
  id = '';
  try
    fh();
  catch ex
    id = ex.identifier;
  end
  assert_isfalse(isempty(id));
end
%=============================================================================
function sandbox = ngen_build_sandbox()
  refRoot = nelsonroot();
  sandbox = [tempdir(), 'ngen_coremodule_', createGUID()];
  mkdir(sandbox);
  mkdir([sandbox, '/modules']);
  mkdir([sandbox, '/CMake']);
  copyfile([refRoot, '/modules/CMakeLists.txt'], [sandbox, '/modules/CMakeLists.txt']);
  copyfile([refRoot, '/CMake/OptionsConfig.cmake'], [sandbox, '/CMake/OptionsConfig.cmake']);
  copyfile([refRoot, '/modules/modules.m.in'], [sandbox, '/modules/modules.m.in']);
  copyfile([refRoot, '/modules/modules.iss'], [sandbox, '/modules/modules.iss']);
end
%=============================================================================
