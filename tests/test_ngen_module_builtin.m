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
NAME = 'mybuiltin';
destParent = [tempdir(), 'test_ngen_', createGUID()];
try
  mkdir(destParent);
  created = ngen.module(NAME, destParent, 'Kind', 'builtin');
  assert_isequal(created, [destParent, '/', NAME]);
  % Expected builtin tree.
  assert_istrue(isfile([created, '/module.json']));
  assert_istrue(isfile([created, '/loader.m']));
  assert_istrue(isfile([created, '/etc/startup.m']));
  assert_istrue(isfile([created, '/etc/finish.m']));
  assert_istrue(isfile([created, '/build_gateway.m']));
  % The native build is driven by builder.m (dlgeneratemake/dlmake); no
  % CMakeLists.txt is scaffolded (it is generated into build/ at build time).
  assert_istrue(isfile([created, '/builder.m']));
  assert_isfalse(isfile([created, '/CMakeLists.txt']));
  assert_istrue(isdir([created, '/builtin/cpp']));
  assert_istrue(isdir([created, '/builtin/include']));
  assert_istrue(isfile([created, '/builtin/cpp/README.md']));
  assert_istrue(isfile([created, '/builtin/include/README.md']));
  % Native sources layout: builder.m adds src/include to the include path, so
  % the scaffold must provide it (otherwise dlgeneratemake rejects the build).
  assert_istrue(isdir([created, '/src/cpp']));
  assert_istrue(isdir([created, '/src/include']));
  assert_istrue(isfile([created, '/src/cpp/README.md']));
  assert_istrue(isfile([created, '/src/include/README.md']));
  assert_istrue(isfile([created, '/functions/', NAME, '_version.m']));
  % module.json declares a builtin module.
  json_txt = fileread([created, '/module.json']);
  assert_istrue(contains(json_txt, '"builtin": true'));
  % startup registers the gateway.
  startup_txt = fileread([created, '/etc/startup.m']);
  assert_istrue(contains(startup_txt, 'addgateway'));
  % Without 'I18n' no localization scaffolding is emitted.
  assert_isfalse(contains(startup_txt, 'i18nHelpers'));
  assert_isfalse(isdir([created, '/locale']));
  % No literal @NGEN_NAME@ token must remain anywhere (content or file name).
  ngen_assert_no_token(created);
  rmdir(destParent, 's');
catch ex
  if isdir(destParent)
    rmdir(destParent, 's');
  end
  rethrow(ex);
end
%=============================================================================
function ngen_assert_no_token(root)
  todo = {root};
  while ~isempty(todo)
    d = todo{end};
    todo(end) = [];
    entries = dir(d);
    for k = 1:numel(entries)
      n = entries(k).name;
      if strcmp(n, '.') || strcmp(n, '..')
        continue;
      end
      p = [d, '/', n];
      assert_isfalse(contains(n, '@NGEN_NAME@'));
      if entries(k).isdir
        todo{end + 1} = p;
      else
        assert_isfalse(contains(fileread(p), '@NGEN_NAME@'));
      end
    end
  end
end
%=============================================================================
