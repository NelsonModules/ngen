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
NAME = 'mymacro';
destParent = [tempdir(), 'test_ngen_', createGUID()];
loaded = false;
try
  mkdir(destParent);
  created = ngen.module(NAME, destParent);
  assert_isequal(created, [destParent, '/', NAME]);
  assert_istrue(isdir(created));
  assert_istrue(isfile([created, '/module.json']));
  assert_istrue(isfile([created, '/loader.m']));
  assert_istrue(isfile([created, '/etc/startup.m']));
  assert_istrue(isfile([created, '/etc/finish.m']));
  assert_istrue(isfile([created, '/functions/', NAME, '_version.m']));
  assert_istrue(isfile([created, '/tests/test_', NAME, '.m']));
  assert_istrue(isfile([created, '/help/en_US/xml/chapter.xml']));
  assert_istrue(isfile([created, '/help/fr_FR/xml/chapter.xml']));
  % module.json must declare a macro (non-builtin) module.
  json_txt = fileread([created, '/module.json']);
  assert_istrue(contains(json_txt, '"builtin": false'));
  % Without 'I18n' the module carries no localization scaffolding: the startup /
  % finish scripts stay free of i18nHelpers and no locale directory is created.
  assert_isfalse(contains(fileread([created, '/etc/startup.m']), 'i18nHelpers'));
  assert_isfalse(contains(fileread([created, '/etc/finish.m']), 'i18nHelpers'));
  assert_isfalse(isdir([created, '/locale']));
  % Load the generated module and call the sample function.
  run([created, '/loader.m']);
  loaded = true;
  assert_istrue(ismodule(NAME));
  run([created, '/etc/startup.m']);
  assert_isequal(mymacro_version(), '1.0.0');
  run([created, '/etc/finish.m']);
  removemodule(NAME);
  loaded = false;
  rmdir(destParent, 's');
catch ex
  if loaded && ismodule(NAME)
    removemodule(NAME);
  end
  if isdir(destParent)
    rmdir(destParent, 's');
  end
  rethrow(ex);
end
%=============================================================================
