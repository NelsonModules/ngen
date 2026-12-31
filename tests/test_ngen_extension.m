%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Non-gated tests for ngen.extension (roadmap Phase 4, item 10). Exercise the
% composition pipeline (fromheader -> module -> gateway -> external-lib wiring)
% WITHOUT building: assert the DryRun plan, the generated module tree, the
% gateway sources, the external_libs.json wiring, the returned draft +
% TODO/warnings, and the argument validation identifiers. The real end-to-end
% build (link a static lib into the builtin, load, call) is the gated
% test_ngen_extension_build.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
addpath([fileparts(mfilename('fullpathext')), '/helpers']);
%=============================================================================
NAME = 'myextmod';
parent = strrep([tempdir(), 'ngen_ext_', createGUID()], '\', '/');
try
  mkdir(parent);

  % A header with two clean scalar prototypes and one that is ambiguous only in
  % width ('long'), so ngen.fromheader emits at least one confirmation TODO.
  header = [parent, '/myext.h'];
  filewrite(header, { ...
    'int myext_add(int a, int b);', ...
    'double myext_scale(double x, double factor);', ...
    'int myext_shift(int value, long amount);' });

  lib = [parent, '/libmyext.a'];
  inc = parent;

  % ---------------------------------------------------------------------------
  % (1) DryRun: return the plan + draft, write NOTHING.
  % ---------------------------------------------------------------------------
  planned = ngen.extension(header, NAME, parent, 'Library', lib, 'IncludeDir', inc, 'DryRun', true);
  assert_istrue(isfield(planned, 'plannedPaths'));
  assert_istrue(iscell(planned.plannedPaths));
  assert_istrue(~isempty(planned.plannedPaths));
  assert_isequal(planned.module, [parent, '/', NAME]);
  assert_isequal(numel(planned.descriptors), 3);
  assert_istrue(~isempty(planned.warnings));       % the 'long' width TODO
  assert_isfalse(isdir([parent, '/', NAME]));      % DryRun wrote nothing

  % ---------------------------------------------------------------------------
  % (2) Real run (no Build): generate the module, gateway and external wiring.
  % ---------------------------------------------------------------------------
  r = ngen.extension(header, NAME, parent, 'Library', lib, 'IncludeDir', inc);
  moduleDir = r.module;
  assert_istrue(isdir(moduleDir));
  assert_istrue(isfile([moduleDir, '/module.json']));
  % No CMakeLists.txt at the root: dlgeneratemake generates one in build/.
  assert_isfalse(isfile([moduleDir, '/CMakeLists.txt']));
  assert_istrue(isfile([moduleDir, '/builder.m']));

  % Gateway sources generated and naming the bound functions.
  gatewayCpp = [moduleDir, '/builtin/cpp/Gateway.cpp'];
  assert_istrue(isfile(gatewayCpp));
  assert_istrue(isfile([moduleDir, '/builtin/cpp/myext_addBuiltin.cpp']));
  assert_istrue(isfile([moduleDir, '/builtin/cpp/myext_scaleBuiltin.cpp']));
  assert_istrue(isfile([moduleDir, '/builtin/include/myext_addBuiltin.hpp']));
  gtxt = fileread(gatewayCpp);
  assert_istrue(~isempty(strfind(gtxt, 'myext_add')));
  assert_istrue(~isempty(strfind(gtxt, 'myext_scale')));
  assert_istrue(~isempty(strfind(gtxt, 'myext_shift')));

  % External-library wiring present and correct.
  extJson = [moduleDir, '/external_libs.json'];
  assert_isequal(r.externalLibsFile, extJson);
  assert_istrue(isfile(extJson));
  ext = jsondecode(fileread(extJson));
  extLibs = cellstr(ext.libraries);
  extIncs = cellstr(ext.includes);
  assert_isequal(numel(extLibs), 1);
  assert_istrue(endsWith(extLibs{1}, 'libmyext.a'));
  assert_isequal(numel(extIncs), 1);
  assert_isequal(extIncs{1}, strrep(inc, '', '/'));

  % builder.m reads that wiring.
  btxt = fileread([moduleDir, '/builder.m']);
  assert_istrue(contains(btxt, 'external_libs.json'));

  % Returned draft carries the descriptors and the confirmation TODOs/warnings.
  assert_isequal(numel(r.descriptors), 3);
  assert_istrue(~isempty(r.todos));
  assert_istrue(~isempty(r.warnings));
  assert_istrue(isfile(r.todoFile));
  assert_istrue(isfile([moduleDir, '/', NAME, '.todo.md']));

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
% Argument validation identifiers.
%=============================================================================
validationParent = strrep([tempdir(), 'ngen_extv_', createGUID()], '\', '/');
try
  mkdir(validationParent);
  goodHeader = [validationParent, '/ok.h'];
  filewrite(goodHeader, {'int f(int a);'});

  % Bad header path -> ngen:existingFileExpected.
  ngen_assert_error_id('ngen.extension([validationParent, ''/nope.h''], ''ok'', validationParent)', ...
    'ngen:existingFileExpectedExistingFileExpected');

  % Bad NAME -> ngen:invalidName.
  ngen_assert_error_id('ngen.extension(goodHeader, ''1bad'', validationParent)', ...
    'ngen:invalidNameNameValidIdentifierZa');

  % Non-existent DESTINATION -> ngen:existingDirectoryExpected.
  ngen_assert_error_id('ngen.extension(goodHeader, ''ok'', [validationParent, ''/does_not_exist''])', ...
    'ngen:existingDirectoryExpected');

  rmdir(validationParent, 's');
catch ex
  if isdir(validationParent)
    try
      rmdir(validationParent, 's');
    catch
    end
  end
  rethrow(ex);
end
%=============================================================================
