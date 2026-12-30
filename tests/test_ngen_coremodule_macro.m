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
sandbox = ngen_build_sandbox();
try
  created = ngen.coremodule(NAME, sandbox, 'Kind', 'macro');
  assert_isequal(created, [sandbox, '/modules/', NAME]);
  % Internal module tree generated.
  assert_istrue(isfile([created, '/loader.m']));
  assert_istrue(isfile([created, '/etc/startup.m']));
  assert_istrue(isfile([created, '/etc/finish.m']));
  assert_istrue(isfile([created, '/CMakeLists.txt']));
  assert_istrue(isfile([created, '/module.iss']));
  assert_istrue(isfile([created, '/module.json']));
  assert_istrue(isfile([created, '/functions/', NAME, '_version.m']));
  assert_istrue(isfile([created, '/tests/test_', NAME, '.m']));
  assert_istrue(isfile([created, '/help/en_US/xml/chapter.xml']));
  assert_istrue(isfile([created, '/help/fr_FR/xml/chapter.xml']));
  % INTERNAL boilerplate (differs from the external ngen.module templates).
  loader_txt = fileread([created, '/loader.m']);
  assert_istrue(contains(loader_txt, 'nelsonroot()'));
  assert_istrue(contains(loader_txt, ['/modules/'' ''', NAME]));
  startup_txt = fileread([created, '/etc/startup.m']);
  assert_istrue(contains(startup_txt, ['modulepath(''', NAME, ''', ''functions'')']));
  finish_txt = fileread([created, '/etc/finish.m']);
  assert_istrue(contains(finish_txt, ['rmpath(modulepath(''', NAME, ''', ''functions''))']));
  % Internal core modules manage localization through the core catalog build, not
  % the external i18nHelpers register block: ngen.coremodule exposes no 'I18n'
  % option, so its startup / finish stay free of it (the opt-in belongs to the
  % external ngen.module / ngen.newmodule verbs).
  assert_isfalse(contains(startup_txt, 'i18nHelpers'));
  assert_isfalse(contains(finish_txt, 'i18nHelpers'));
  % No literal token must remain anywhere.
  ngen_assert_no_token(created);
  % Each of the four wiring files contains the entry exactly once.
  cmake_txt = fileread([sandbox, '/modules/CMakeLists.txt']);
  assert_isequal(ngen_count(cmake_txt, 'DEMOINT'), 1);
  opt_txt = fileread([sandbox, '/CMake/OptionsConfig.cmake']);
  assert_isequal(ngen_count(opt_txt, 'DEMOINT'), 1);
  mods_txt = fileread([sandbox, '/modules/modules.m.in']);
  assert_isequal(ngen_count(mods_txt, '{''demoint'', @WITH_DEMOINT_MODULE@};'), 1);
  iss_txt = fileread([sandbox, '/modules/modules.iss']);
  assert_isequal(ngen_count(iss_txt, '#include "demoint/module.iss"'), 1);
  % Idempotency guard: a second run must error.
  msg = '';
  try
    ngen.coremodule(NAME, sandbox, 'Kind', 'macro');
  catch ex
    msg = ex.identifier;
  end
  assert_istrue(startsWith(msg, 'ngen:targetAlreadyExists') || startsWith(msg, 'ngen:alreadyWired'));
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
