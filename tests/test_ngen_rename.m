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
addpath([fileparts(mfilename('fullpathext')), '/helpers']);
%=============================================================================
destParent = strrep([tempdir(), 'test_ngen_', createGUID()], '\', '/');
loaded = false;
loadedName = '';
try
  mkdir(destParent);

  % ---- (1) Macro module: rename and load under the new name. ----------------
  created = strrep(ngen.module('oldmac', destParent), '\', '/');
  renamed = strrep(ngen.rename(created, 'newmac'), '\', '/');
  assert_isequal(renamed, [destParent, '/newmac']);
  assert_istrue(isdir(renamed));
  assert_isfalse(isdir(created));

  % module.json title and .m boilerplate now reference the new name.
  mj = fileread([renamed, '/module.json']);
  assert_istrue(contains(mj, '"title": "newmac"'));
  assert_isfalse(contains(mj, '"title": "oldmac"'));
  ld = fileread([renamed, '/loader.m']);
  assert_istrue(contains(ld, '''newmac'''));
  su = fileread([renamed, '/etc/startup.m']);
  assert_istrue(contains(su, '''newmac'''));
  assert_isfalse(contains(su, '''oldmac'''));
  fi = fileread([renamed, '/etc/finish.m']);
  assert_istrue(contains(fi, '''newmac'''));

  % The renamed module loads under the new name (the sample function keeps its
  % own file name, which rename does not touch).
  run([renamed, '/loader.m']);
  loaded = true; loadedName = 'newmac';
  assert_istrue(ismodule('newmac'));
  run([renamed, '/etc/startup.m']);
  assert_isequal(oldmac_version(), '1.0.0');
  run([renamed, '/etc/finish.m']);
  removemodule('newmac');
  loaded = false; loadedName = '';

  % Renaming onto an existing target directory is refused.
  ngen.module('taken', destParent);
  ngen_assert_error_id('ngen.rename(renamed, ''taken'')', ...
    'ngen:targetAlreadyExistsTargetModuleDirectoryAlready');

  % ---- (2) Builtin module: gateway name + CMake naming are updated. ---------
  b = strrep(ngen.module('oldbi', destParent, 'Kind', 'builtin'), '\', '/');
  F = struct();
  F.NELSON_NAME = 'oldbi_add';
  F.NELSON_NAMESPACE = 'Oldbi';
  F.MODULE_NAME = 'oldbi';
  F.SYMBOL = 'c_add';
  F.LANGUAGE = 'c';
  F.VARIABLES = struct([]);
  F.VARIABLES(1).NAME = 'A'; F.VARIABLES(1).TYPE = 'integer'; F.VARIABLES(1).MODE = 'input';
  F.VARIABLES(2).NAME = 'B'; F.VARIABLES(2).TYPE = 'integer'; F.VARIABLES(2).MODE = 'input';
  F.VARIABLES(3).NAME = 'R'; F.VARIABLES(3).TYPE = 'integer'; F.VARIABLES(3).MODE = 'output';
  ngen.gateway(F, b);

  b2 = strrep(ngen.rename(b, 'newbi'), '\', '/');
  assert_isequal(b2, [destParent, '/newbi']);
  gw = fileread([b2, '/builtin/cpp/Gateway.cpp']);
  assert_istrue(contains(gw, 'const std::wstring gatewayName = L"newbi";'));
  assert_isfalse(contains(gw, 'L"oldbi"'));
  % The builtin wrapper sources keep their own (NELSON_NAME) file names.
  assert_istrue(isfile([b2, '/builtin/cpp/oldbi_addBuiltin.cpp']));
  % builder.m builds libnls<Cap>_builtin from the new module name.
  bm = fileread([b2, '/builder.m']);
  assert_istrue(contains(bm, 'newbi_build_native_gateway(''newbi'''));
  assert_isfalse(contains(bm, 'oldbi'));
  % startup.m / finish.m load and unload the gateway under the new name.
  bsu = fileread([b2, '/etc/startup.m']);
  assert_istrue(contains(bsu, 'modulepath(''newbi'', ''builtin'')'));
  assert_isfalse(contains(bsu, 'oldbi'));
  assert_isfalse(contains(fileread([b2, '/etc/finish.m']), 'oldbi'));
  bj = fileread([b2, '/module.json']);
  assert_istrue(contains(bj, '"title": "newbi"'));

  rmdir(destParent, 's');
catch ex
  if loaded && ismodule(loadedName)
    removemodule(loadedName);
  end
  if isdir(destParent)
    rmdir(destParent, 's');
  end
  rethrow(ex);
end
%=============================================================================
