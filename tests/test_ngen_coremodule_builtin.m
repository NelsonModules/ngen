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
NAME = 'demoint';
NAME_CAP = 'Demoint';
sandbox = ngen_build_sandbox();
try
  created = ngen.coremodule(NAME, sandbox, 'Kind', 'builtin', 'Core', false);
  assert_isequal(created, [sandbox, '/modules/', NAME]);
  % Internal builtin tree.
  assert_istrue(isfile([created, '/loader.m']));
  assert_istrue(isfile([created, '/etc/startup.m']));
  assert_istrue(isfile([created, '/etc/finish.m']));
  assert_istrue(isfile([created, '/CMakeLists.txt']));
  assert_istrue(isfile([created, '/module.iss']));
  assert_istrue(isfile([created, '/module.json']));
  assert_istrue(isdir([created, '/builtin/cpp']));
  assert_istrue(isdir([created, '/builtin/include']));
  assert_istrue(isdir([created, '/builtin/c']));
  % Hand-maintained Windows project (double wiring).
  vcxproj = [created, '/builtin/c/nls', NAME_CAP, '_builtin.vcxproj'];
  filters = [created, '/builtin/c/nls', NAME_CAP, '_builtin.vcxproj.filters'];
  assert_istrue(isfile(vcxproj));
  assert_istrue(isfile(filters));
  % module.json declares a builtin module; startup uses the builtin form.
  json_txt = fileread([created, '/module.json']);
  assert_istrue(contains(json_txt, '"builtin": true'));
  startup_txt = fileread([created, '/etc/startup.m']);
  assert_istrue(contains(startup_txt, ['addgateway(modulepath(''', NAME, ''', ''builtin''), ''', NAME, ''')']));
  % Internal loader boilerplate (nelsonroot, not fileparts(nfilename)).
  loader_txt = fileread([created, '/loader.m']);
  assert_istrue(contains(loader_txt, 'nelsonroot()'));
  % Sample builtin sources produced by ngen.gateway (modern ArrayOf API).
  builtin_cpp = fileread([created, '/builtin/cpp/', NAME, '_sumBuiltin.cpp']);
  assert_istrue(isfile([created, '/builtin/cpp/', NAME, '_sumBuiltin.cpp']));
  assert_istrue(isfile([created, '/builtin/include/', NAME, '_sumBuiltin.hpp']));
  assert_istrue(isfile([created, '/builtin/cpp/Gateway.cpp']));
  assert_istrue(contains(builtin_cpp, 'dataPointer()'));
  assert_istrue(contains(builtin_cpp, 'nargincheck'));
  % No obsolete API calls in the generated wrapper.
  assert_isfalse(contains(builtin_cpp, 'getDataPointer'));
  assert_isfalse(contains(builtin_cpp, 'getContentAsCString'));
  % Native sample symbol stub present so the module links.
  assert_istrue(isfile([created, '/builtin/cpp/', NAME, '_sum.c']));
  % vcxproj references the generated sources and carries the exports define.
  vcx_txt = fileread(vcxproj);
  assert_istrue(contains(vcx_txt, 'NLSDEMOINT_BUILTIN_EXPORTS'));
  assert_istrue(contains(vcx_txt, [NAME, '_sumBuiltin.cpp']));
  assert_istrue(contains(vcx_txt, 'nlsDemoint_builtin'));
  % No literal token must remain anywhere.
  ngen_assert_no_token(created);
  % Wiring: optional module -> present in all four files incl. OptionsConfig.
  cmake_txt = fileread([sandbox, '/modules/CMakeLists.txt']);
  assert_isequal(ngen_count(cmake_txt, 'DEMOINT'), 1);
  opt_txt = fileread([sandbox, '/CMake/OptionsConfig.cmake']);
  assert_isequal(ngen_count(opt_txt, 'DEMOINT'), 1);
  mods_txt = fileread([sandbox, '/modules/modules.m.in']);
  assert_isequal(ngen_count(mods_txt, '{''demoint'', @WITH_DEMOINT_MODULE@};'), 1);
  iss_txt = fileread([sandbox, '/modules/modules.iss']);
  assert_isequal(ngen_count(iss_txt, '#include "demoint/module.iss"'), 1);
  rmdir(sandbox, 's');
catch ex
  if isdir(sandbox)
    rmdir(sandbox, 's');
  end
  rethrow(ex);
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
function n = ngen_count(str, needle)
  n = numel(strfind(str, needle));
end
%=============================================================================
function ngen_assert_no_token(root)
  todo = {root};
  while ~isempty(todo)
    d = todo{end};
    todo(end) = [];
    entries = dir(d);
    for k = 1:numel(entries)
      nm = entries(k).name;
      if strcmp(nm, '.') || strcmp(nm, '..')
        continue;
      end
      p = [d, '/', nm];
      assert_isfalse(contains(nm, '@NGEN_'));
      if entries(k).isdir
        todo{end + 1} = p;
      else
        assert_isfalse(contains(fileread(p), '@NGEN_'));
      end
    end
  end
end
%=============================================================================
