%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen.clean removes BUILD ARTIFACTS only: it deletes the cmake/MSBuild output
% trees and object/linker byproducts of a scaffolded builtin module while leaving
% every source and generated tracked file intact. DryRun writes nothing.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
parent = strrep([tempdir(), 'ngen_clean_', createGUID()], '\', '/');
try
  mkdir(parent);

  % A builtin module has builtin/cpp + builtin/include + Gateway.cpp + builder.m.
  m = strrep(ngen.module('cleanme', parent, 'Kind', 'builtin'), '\', '/');

  % --- Fabricate a realistic set of build artifacts. -------------------------
  mkdir([m, '/build/CMakeFiles']);
  filewrite([m, '/build/CMakeFiles/foo.stamp'], 'x');
  filewrite([m, '/CMakeCache.txt'], 'x');
  filewrite([m, '/build/cmake_install.cmake'], 'x');
  mkdir([m, '/x64/Release']);
  filewrite([m, '/x64/Release/cleanme.obj'], 'x');
  mkdir([m, '/bin']);
  filewrite([m, '/bin/cleanme.dll'], 'x');
  mkdir([m, '/builtin/c/x64']);
  filewrite([m, '/builtin/c/cleanme.obj'], 'x');
  filewrite([m, '/builtin/c/cleanme.tlog'], 'x');
  filewrite([m, '/builtin/c/cleanme.pdb'], 'x');
  filewrite([m, '/builtin/c/cleanme.exp'], 'x');
  filewrite([m, '/builtin/c/nlsCleanme_builtin.lib'], 'x');
  % A compiled gateway library that landed in builtin/ (a real build output).
  filewrite([m, '/builtin/libnlsCleanme_builtin.dll'], 'x');

  % Sources / generated tracked files that must SURVIVE.
  assert_istrue(isfile([m, '/module.json']));
  assert_istrue(isfile([m, '/loader.m']));
  assert_istrue(isfile([m, '/builder.m']));
  gatewaySrc = [m, '/builtin/cpp/Gateway.cpp'];
  hasGateway = isfile(gatewaySrc);   % a fresh builtin may not have one yet
  functionsCount = numel(dir([m, '/functions']));

  % --- (1) DryRun lists the artifacts but writes nothing. --------------------
  planned = ngen.clean(m, 'DryRun', true);
  assert_istrue(iscell(planned));
  assert_isfalse(isempty(planned));
  % Everything is still on disk after a dry run.
  assert_istrue(isdir([m, '/build']));
  assert_istrue(isfile([m, '/CMakeCache.txt']));
  assert_istrue(isfile([m, '/builtin/c/cleanme.obj']));
  assert_istrue(isfile([m, '/builtin/libnlsCleanme_builtin.dll']));

  % --- (2) Real clean removes exactly the build artifacts. -------------------
  removed = ngen.clean(m);
  assert_istrue(iscell(removed));
  assert_isfalse(isempty(removed));

  % Artifacts are gone.
  assert_isfalse(isdir([m, '/build']));
  assert_isfalse(isdir([m, '/x64']));
  assert_isfalse(isdir([m, '/bin']));
  assert_isfalse(isdir([m, '/builtin/c/x64']));
  assert_isfalse(isfile([m, '/CMakeCache.txt']));
  assert_isfalse(isfile([m, '/builtin/c/cleanme.obj']));
  assert_isfalse(isfile([m, '/builtin/c/cleanme.tlog']));
  assert_isfalse(isfile([m, '/builtin/c/cleanme.pdb']));
  assert_isfalse(isfile([m, '/builtin/c/cleanme.exp']));
  assert_isfalse(isfile([m, '/builtin/c/nlsCleanme_builtin.lib']));
  assert_isfalse(isfile([m, '/builtin/libnlsCleanme_builtin.dll']));

  % Sources and generated tracked files are intact.
  assert_istrue(isfile([m, '/module.json']));
  assert_istrue(isfile([m, '/loader.m']));
  assert_istrue(isfile([m, '/builder.m']));
  assert_istrue(isdir([m, '/builtin/cpp']));
  assert_istrue(isdir([m, '/builtin/include']));
  assert_istrue(isdir([m, '/functions']));
  assert_isequal(numel(dir([m, '/functions'])), functionsCount);
  if hasGateway
    assert_istrue(isfile(gatewaySrc));
  end

  % The module still validates as a well-formed module after cleaning.
  r = ngen.doctor(m);
  assert_istrue(isfield(r, 'ok'));

  % --- (3) A second clean is a no-op (nothing left to remove). ---------------
  again = ngen.clean(m);
  assert_istrue(isempty(again));

  rmdir(parent, 's');
catch ex
  if isdir(parent)
    try
      rmdir(parent, 's');
    catch
    end
  end
  rethrow(ex);
end
%=============================================================================
