%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Tier-2 build test for the builtin profile, end to end:
%   scaffold a builtin module, author a native C symbol, run ngen.gateway to
%   emit the wrapper + gateway, then
%   (1) BUILD the generated module with ngen.build. ngen.build detects the
%       builtin kind (module.json "builtin": true), builds it like the
%       generated builder.m (dlgeneratemake generates the CMakeLists.txt in
%       build/, dlmake builds it; none in the module) against the real Nelson
%       SDK (compiling the <name>Builtin.cpp WRAPPER,
%       Gateway.cpp and the native symbol), and returns the loadable gateway
%       library path (libnls<Module>_builtin in the module's builtin/); then
%   (2) LOAD the freshly built module into this Nelson session (addmodule runs
%       the generated startup.m: addgateway + addpath) and CALL the builtin,
%       asserting the native computation ran (2 + 3 == 5).
%
% Gated on toolchain availability: ngen.build raises
% ngen:toolchainNotFound* when cmake, a compiler or the Nelson SDK libraries
% are absent; the test then skips cleanly (returns).
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
NAME = 'btadd';
parent = ngen_fwd([tempdir(), 'ngen_t2b_', createGUID()]);
loaded = false;
try
  mkdir(parent);
  created = ngen_fwd(ngen.module(NAME, parent, 'Kind', 'builtin'));

  % Author a tiny native C symbol implementing add of two ints.
  filewrite([created, '/builtin/cpp/c_add.c'], { ...
    'int c_add(const int *A, const int *B, int *R)', ...
    '{', ...
    '    *R = *A + *B;', ...
    '    return 0;', ...
    '}' });

  % FUNCTIONS descriptor whose SYMBOL matches the native symbol.
  F = struct();
  F.NELSON_NAME = [NAME, '_add'];
  F.NELSON_NAMESPACE = 'Btadd';
  F.MODULE_NAME = NAME;
  F.SYMBOL = 'c_add';
  F.LANGUAGE = 'c';
  F.VARIABLES = struct([]);
  F.VARIABLES(1).NAME = 'A'; F.VARIABLES(1).TYPE = 'integer'; F.VARIABLES(1).MODE = 'input';
  F.VARIABLES(2).NAME = 'B'; F.VARIABLES(2).TYPE = 'integer'; F.VARIABLES(2).MODE = 'input';
  F.VARIABLES(3).NAME = 'R'; F.VARIABLES(3).TYPE = 'integer'; F.VARIABLES(3).MODE = 'output';
  ngen.gateway(F, created);

  gatewayCpp = [created, '/builtin/cpp/Gateway.cpp'];
  wrapperCpp = [created, '/builtin/cpp/', NAME, '_addBuiltin.cpp'];
  wrapperHpp = [created, '/builtin/include/', NAME, '_addBuiltin.hpp'];
  assert_istrue(isfile(gatewayCpp));
  assert_istrue(isfile(wrapperCpp));
  assert_istrue(isfile(wrapperHpp));

  % (1) Build the generated module with ngen.build. It compiles the wrapper +
  % gateway + native source and emits the loadable gateway library into the
  % module's builtin/ directory, returning its path.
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
  assert_isequal(numel(artifacts), 1);
  gatewayLib = ngen_fwd(artifacts{1});
  assert_istrue(isfile(gatewayLib));

  % The gateway library must land in builtin/ under the name addgateway resolves.
  capName = [upper(NAME(1)), NAME(2:end)];
  expectedLib = [created, '/builtin/libnls', capName, '_builtin', ngen_shared_ext()];
  assert_isequal(gatewayLib, expectedLib);

  % (2) Load the freshly built module and call the builtin for real.
  addmodule(created, NAME);
  loaded = true;
  R = btadd_add(int32(2), int32(3));
  assert_isequal(class(R), 'int32');
  assert_isequal(double(R), 5);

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
function ext = ngen_shared_ext()
  if ispc()
    ext = '.dll';
  elseif ismac()
    ext = '.dylib';
  else
    ext = '.so';
  end
end
%=============================================================================
