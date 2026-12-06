%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% A fresh builtin scaffold (no native source, no built gateway yet):
%   (1) its loader works: startup.m skips the missing gateway with a notice,
%       and the macros are on the path;
%   (2) its generated sample test passes and checks the requested version;
%   (3) removemodule runs finish.m without error;
%   (4) ngen.build says there is nothing to build yet.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
NAME = 'btfresh';
parent = strrep([tempdir(), 'ngen_btf_', createGUID()], '\', '/');
loaded = false;
try
  mkdir(parent);
  created = strrep(ngen.module(NAME, parent, 'Kind', 'builtin', 'I18n', true, 'Version', '0.1.0'), '\', '/');
  capName = [upper(NAME(1)), NAME(2:end)];
  gatewayLib = [created, '/builtin/libnls', capName, '_builtin', getdynlibext()];
  assert_isfalse(isfile(gatewayLib));

  % startup.m guards both gateway calls on the library file.
  su = fileread([created, '/etc/startup.m']);
  assert_istrue(contains(su, ['if isfile(modulepath(''', NAME, ''', ''builtin''))']));
  fi = fileread([created, '/etc/finish.m']);
  assert_istrue(contains(fi, ['if isfile(modulepath(''', NAME, ''', ''builtin''))']));

  % (1) Load the module: no error, one notice, macros available.
  out = evalc('run([created, ''/loader.m'']);');
  loaded = true;
  assert_istrue(ismodule(NAME));
  assert_istrue(contains(out, 'native gateway not built yet'));
  assert_isequal(btfresh_version(), '0.1.0');

  % (2) The generated sample test checks the requested version.
  testFile = [created, '/tests/test_', NAME, '.m'];
  assert_istrue(contains(fileread(testFile), '''0.1.0'''));
  run(testFile);

  % (3) Unload: finish.m skips removegateway as well.
  removemodule(NAME);
  loaded = false;
  assert_isfalse(ismodule(NAME));

  % (4) No native source yet: ngen.build has nothing to build.
  ok = false;
  try
    ngen.build(created);
  catch ex
    ok = startsWith(ex.identifier, 'ngen:nothingToBuild') || startsWith(ex.identifier, 'ngen:toolchainNotFound');
  end
  assert_istrue(ok);

  rmdir(parent, 's');
catch ex
  if loaded
    try
      removemodule(NAME);
    catch
    end
  end
  if isdir(parent)
    try
      rmdir(parent, 's');
    catch
    end
  end
  rethrow(ex);
end
%=============================================================================
