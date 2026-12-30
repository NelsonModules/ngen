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
NAME = 'ceauto';
NAME_CAP = 'Ceauto';
INC_DIR = '$(SolutionDir)modules/characters_encoding/src/include';
PROJ = 'nlsCharacters_encoding.vcxproj';
GUID = '{a75dc538-eefa-4873-888b-a034a7ee72c5}';
sandbox = ngen_build_sandbox();
try
  created = strrep(ngen.coremodule(NAME, sandbox, 'Kind', 'builtin', 'Core', false), '\', '/');
  vcxproj = [created, '/builtin/c/nls', NAME_CAP, '_builtin.vcxproj'];
  assert_istrue(isfile(vcxproj));

  % The default sample includes only headers the template already carries, so
  % nothing from characters_encoding is wired yet.
  vcx0 = fileread(vcxproj);
  assert_isfalse(contains(vcx0, INC_DIR));
  assert_isfalse(contains(vcx0, PROJ));

  % Drop a builtin source that #includes a core header OUTSIDE the fixed set,
  % then re-generate so the autowire scan runs.
  filewrite([created, '/builtin/cpp/', NAME, '_uses_encoding.cpp'], { ...
    '#include "characters_encoding.hpp"', ...
    'void ceauto_uses_encoding_touch(void) {}' });
  F = ngen_sample_function(NAME, NAME_CAP);
  ngen.gateway(F, created);

  % The include directory is now present in every ClCompile config block (4),
  % and the ProjectReference (with the right GUID) has been added.
  vcx1 = fileread(vcxproj);
  assert_istrue(contains(vcx1, INC_DIR));
  assert_isequal(ngen_count(vcx1, INC_DIR), 4);
  assert_istrue(contains(vcx1, PROJ));
  assert_istrue(contains(vcx1, GUID));
  assert_isequal(ngen_count(vcx1, ['<ProjectReference Include="..\..\..\characters_encoding\src\c\', PROJ, '">']), 1);

  % Idempotent: re-generating does not duplicate the include dir or the ref.
  ngen.gateway(F, created);
  vcx2 = fileread(vcxproj);
  assert_isequal(ngen_count(vcx2, INC_DIR), 4);
  assert_isequal(ngen_count(vcx2, PROJ), 1);

  rmdir(sandbox, 's');
catch ex
  if isdir(sandbox)
    rmdir(sandbox, 's');
  end
  rethrow(ex);
end
%=============================================================================
function F = ngen_sample_function(NAME, NAME_CAP)
  F = struct();
  F.NELSON_NAME = [NAME, '_sum'];
  F.NELSON_NAMESPACE = NAME_CAP;
  F.MODULE_NAME = NAME;
  F.SYMBOL = 'sum';
  F.LANGUAGE = 'c';
  F.VARIABLES = struct([]);
  F.VARIABLES(1).NAME = 'A'; F.VARIABLES(1).TYPE = 'integer'; F.VARIABLES(1).MODE = 'input';
  F.VARIABLES(2).NAME = 'B'; F.VARIABLES(2).TYPE = 'integer'; F.VARIABLES(2).MODE = 'input';
  F.VARIABLES(3).NAME = 'OUTPUT'; F.VARIABLES(3).TYPE = 'integer'; F.VARIABLES(3).MODE = 'output';
end
%=============================================================================
function sandbox = ngen_build_sandbox()
  refRoot = nelsonroot();
  sandbox = [tempdir(), 'ngen_autowire_', createGUID()];
  mkdir(sandbox);
  mkdir([sandbox, '/modules']);
  mkdir([sandbox, '/CMake']);
  copyfile([refRoot, '/modules/CMakeLists.txt'], [sandbox, '/modules/CMakeLists.txt']);
  copyfile([refRoot, '/CMake/OptionsConfig.cmake'], [sandbox, '/CMake/OptionsConfig.cmake']);
  copyfile([refRoot, '/modules/modules.m.in'], [sandbox, '/modules/modules.m.in']);
  copyfile([refRoot, '/modules/modules.iss'], [sandbox, '/modules/modules.iss']);
end
%=============================================================================
function n = ngen_count(str, needle)
  n = numel(strfind(str, needle));
end
%=============================================================================
