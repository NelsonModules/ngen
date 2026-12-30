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
destParent = [tempdir(), 'test_ngen_fd_', createGUID()];
try
  mkdir(destParent);

  % --- DryRun on ngen.module: returns planned paths and writes NOTHING. ----
  NAME = 'drymod';
  target = strrep([destParent, '/', NAME], '\', '/');
  planned = ngen.module(NAME, destParent, 'DryRun', true);
  assert_istrue(iscell(planned));
  assert_istrue(~isempty(planned));
  % Nothing was written.
  assert_isfalse(isdir(target));
  % The plan mentions the target root and known rendered files.
  assert_istrue(any(strcmp(planned, target)));
  assert_istrue(any(strcmp(planned, [target, '/module.json'])));
  assert_istrue(any(strcmp(planned, [target, '/loader.m'])));
  assert_istrue(any(strcmp(planned, [target, '/functions/', NAME, '_version.m'])));
  % No planned path may retain the raw template token or the '.in' suffix.
  for k = 1:numel(planned)
    assert_isfalse(contains(planned{k}, '@NGEN_NAME@'));
    assert_isfalse(strcmp(planned{k}(max(1, end-2):end), '.in'));
  end

  % --- DryRun on ngen.blocklib. ------------------------------------------
  NFNAME = 'dryblk';
  nftarget = strrep([destParent, '/', NFNAME], '\', '/');
  nfplanned = ngen.blocklib(NFNAME, destParent, 'DryRun', true);
  assert_istrue(iscell(nfplanned));
  assert_isfalse(isdir(nftarget));
  assert_istrue(any(strcmp(nfplanned, [nftarget, '/library.json'])));
  assert_istrue(any(strcmp(nfplanned, [nftarget, '/', NFNAME, '.cpp'])));

  % --- Force on ngen.module: overwrite an existing target. ---------------
  FNAME = 'forcemod';
  ftarget = strrep(ngen.module(FNAME, destParent), '\', '/');
  assert_istrue(isdir(ftarget));
  % Drop a stray marker inside the module; a real overwrite must remove it.
  marker = [ftarget, '/STRAY_MARKER.txt'];
  filewrite(marker, {'stray'});
  assert_istrue(isfile(marker));
  % Without Force, a second scaffold must refuse.
  msg = '';
  try
    ngen.module(FNAME, destParent);
  catch ex
    msg = ex.identifier;
  end
  assert_istrue(startsWith(msg, 'ngen:targetAlreadyExists'));
  % With Force, it regenerates: stray marker gone, expected files present.
  ftarget2 = strrep(ngen.module(FNAME, destParent, 'Force', true), '\', '/');
  assert_isequal(ftarget2, ftarget);
  assert_isfalse(isfile(marker));
  assert_istrue(isfile([ftarget, '/module.json']));

  rmdir(destParent, 's');
catch ex
  if isdir(destParent)
    rmdir(destParent, 's');
  end
  rethrow(ex);
end
%=============================================================================
% The part below needs the Nelson sources.
skip_testsuite(~isfile([nelsonroot(), '/modules/CMakeLists.txt']), 'Nelson source tree required');
%=============================================================================
% --- DryRun / Force on ngen.coremodule (hermetic sandbox). ---------------
CMNAME = 'drycore';
sandbox = ngen_build_sandbox();
try
  cmtarget = strrep([sandbox, '/modules/', CMNAME], '\', '/');
  cmake_before = fileread([sandbox, '/modules/CMakeLists.txt']);

  planned = ngen.coremodule(CMNAME, sandbox, 'Kind', 'builtin', 'DryRun', true);
  assert_istrue(iscell(planned));
  assert_istrue(~isempty(planned));
  % Nothing written: no module dir, wiring files untouched.
  assert_isfalse(isdir(cmtarget));
  assert_isequal(fileread([sandbox, '/modules/CMakeLists.txt']), cmake_before);
  % Plan mentions the builtin gateway outputs.
  assert_istrue(any(strcmp(planned, [cmtarget, '/builtin/cpp/Gateway.cpp'])));

  % Real generation, then Force overwrite (dir already exists AND wired).
  created = strrep(ngen.coremodule(CMNAME, sandbox, 'Kind', 'macro'), '\', '/');
  assert_istrue(isdir(created));
  marker = [created, '/STRAY_MARKER.txt'];
  filewrite(marker, {'stray'});
  created2 = strrep(ngen.coremodule(CMNAME, sandbox, 'Kind', 'macro', 'Force', true), '\', '/');
  assert_isequal(created2, created);
  assert_isfalse(isfile(marker));
  % Wiring stayed idempotent (entry present exactly once).
  cmake_txt = fileread([sandbox, '/modules/CMakeLists.txt']);
  assert_isequal(numel(strfind(cmake_txt, 'DRYCORE')), 1);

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
  sandbox = [tempdir(), 'ngen_fd_core_', createGUID()];
  mkdir(sandbox);
  mkdir([sandbox, '/modules']);
  mkdir([sandbox, '/CMake']);
  copyfile([refRoot, '/modules/CMakeLists.txt'], [sandbox, '/modules/CMakeLists.txt']);
  copyfile([refRoot, '/CMake/OptionsConfig.cmake'], [sandbox, '/CMake/OptionsConfig.cmake']);
  copyfile([refRoot, '/modules/modules.m.in'], [sandbox, '/modules/modules.m.in']);
  copyfile([refRoot, '/modules/modules.iss'], [sandbox, '/modules/modules.iss']);
end
%=============================================================================
