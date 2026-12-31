%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Add a second builtin to an existing builtin module and assert the regenerated
% Gateway.cpp lists BOTH the old and the new builtin. A GATED build then
% compiles the extended module, loads it, and calls both builtins.
% Short tempdir paths are used so the gated MSBuild stays well under MAX_PATH.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
addpath([fileparts(mfilename('fullpathext')), '/helpers']);
%=============================================================================
NAME = 'twob';
parent = ngen_fwd([tempdir(), 'ng_ab_', createGUID()]);
loaded = false;
try
  mkdir(parent);
  created = ngen_fwd(ngen.module(NAME, parent, 'Kind', 'builtin'));

  % First builtin: add(A, B). Author its native symbol and generate it with the
  % normal ngen.gateway path.
  filewrite([created, '/builtin/cpp/c_add.c'], { ...
    'int c_add(const int *A, const int *B, int *R)', '{', '    *R = *A + *B;', '    return 0;', '}' });
  F1 = struct();
  F1.NELSON_NAME = [NAME, '_add'];
  F1.NELSON_NAMESPACE = 'Twob';
  F1.MODULE_NAME = NAME;
  F1.SYMBOL = 'c_add';
  F1.LANGUAGE = 'c';
  F1.VARIABLES = struct([]);
  F1.VARIABLES(1).NAME = 'A'; F1.VARIABLES(1).TYPE = 'integer'; F1.VARIABLES(1).MODE = 'input';
  F1.VARIABLES(2).NAME = 'B'; F1.VARIABLES(2).TYPE = 'integer'; F1.VARIABLES(2).MODE = 'input';
  F1.VARIABLES(3).NAME = 'R'; F1.VARIABLES(3).TYPE = 'integer'; F1.VARIABLES(3).MODE = 'output';
  ngen.gateway(F1, created);

  % Second builtin: sub(A, B), added with ngen.addbuiltin to the EXISTING module.
  filewrite([created, '/builtin/cpp/c_sub.c'], { ...
    'int c_sub(const int *A, const int *B, int *R)', '{', '    *R = *A - *B;', '    return 0;', '}' });
  F2 = struct();
  F2.NELSON_NAME = [NAME, '_sub'];
  F2.NELSON_NAMESPACE = 'Twob';
  F2.MODULE_NAME = NAME;
  F2.SYMBOL = 'c_sub';
  F2.LANGUAGE = 'c';
  F2.VARIABLES = struct([]);
  F2.VARIABLES(1).NAME = 'A'; F2.VARIABLES(1).TYPE = 'integer'; F2.VARIABLES(1).MODE = 'input';
  F2.VARIABLES(2).NAME = 'B'; F2.VARIABLES(2).TYPE = 'integer'; F2.VARIABLES(2).MODE = 'input';
  F2.VARIABLES(3).NAME = 'R'; F2.VARIABLES(3).TYPE = 'integer'; F2.VARIABLES(3).MODE = 'output';
  ngen.addbuiltin(created, F2);

  % The new wrapper sources exist and the old ones are preserved.
  assert_istrue(isfile([created, '/builtin/include/', NAME, '_addBuiltin.hpp']));
  assert_istrue(isfile([created, '/builtin/include/', NAME, '_subBuiltin.hpp']));
  assert_istrue(isfile([created, '/builtin/cpp/', NAME, '_addBuiltin.cpp']));
  assert_istrue(isfile([created, '/builtin/cpp/', NAME, '_subBuiltin.cpp']));

  % Gateway.cpp lists BOTH builtins (includes + table rows) with the module name.
  gw = fileread([created, '/builtin/cpp/Gateway.cpp']);
  assert_istrue(contains(gw, 'const std::wstring gatewayName = L"twob";'));
  assert_istrue(contains(gw, '#include "twob_addBuiltin.hpp"'));
  assert_istrue(contains(gw, '#include "twob_subBuiltin.hpp"'));
  assert_istrue(contains(gw, '{ "twob_add", (ptrBuiltin)Nelson::TwobGateway::twob_addBuiltin, 1, 2, CPP_BUILTIN },'));
  assert_istrue(contains(gw, '{ "twob_sub", (ptrBuiltin)Nelson::TwobGateway::twob_subBuiltin, 1, 2, CPP_BUILTIN },'));

  % Adding a builtin whose name clashes with an existing one is refused.
  ngen_assert_error_id('ngen.addbuiltin(created, F1)', ...
    'ngen:builtinAlreadyExists');

  % ---- GATED build: compile the extended module, load it, call both. --------
  try
    artifacts = ngen.build(created);
  catch ex
    if startsWith(ex.identifier, 'ngen:toolchainNotFound')
      rmdir(parent, 's');
      return % toolchain absent: skip cleanly
    end
    rethrow(ex);
  end
  assert_istrue(iscell(artifacts));
  gatewayLib = ngen_fwd(artifacts{1});
  assert_istrue(isfile(gatewayLib));

  addmodule(created, NAME);
  loaded = true;
  R1 = twob_add(int32(2), int32(3));
  R2 = twob_sub(int32(10), int32(4));
  assert_isequal(double(R1), 5);
  assert_isequal(double(R2), 6);

  removemodule(NAME);
  loaded = false;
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
function p = ngen_fwd(p)
  p = strrep(p, '\', '/');
end
%=============================================================================
