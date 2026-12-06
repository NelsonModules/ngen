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
% (1) ngen.version() still returns the ngen own version.
v = ngen.version();
assert_istrue(ischar(v));
assert_istrue(~isempty(regexp(v, '^[0-9]', 'once')));
%=============================================================================
destParent = strrep([tempdir(), 'test_ngen_', createGUID()], '\', '/');
try
  mkdir(destParent);
  m = strrep(ngen.module('vermod', destParent, 'Version', '1.0.0'), '\', '/');

  % (2) Read-only form returns the module current version.
  assert_isequal(ngen.version(m), '1.0.0');

  % (3) Patch bump.
  nv = ngen.version(m, 'bump', 'patch');
  assert_isequal(nv, '1.0.1');
  man = jsondecode(fileread([m, '/module.json']));
  assert_isequal(man.version, '1.0.1');
  % Other fields survive the targeted rewrite.
  assert_isequal(man.module, 'vermod');
  chg = fileread([m, '/CHANGELOG.md']);
  assert_istrue(contains(chg, '## [1.0.1]'));

  % (4) Minor bump zeroes patch; newest entry is prepended above the previous.
  assert_isequal(ngen.version(m, 'bump', 'minor'), '1.1.0');
  man = jsondecode(fileread([m, '/module.json']));
  assert_isequal(man.version, '1.1.0');
  chg = fileread([m, '/CHANGELOG.md']);
  assert_istrue(contains(chg, '## [1.1.0]'));
  assert_istrue(strfind(chg, '## [1.1.0]') < strfind(chg, '## [1.0.1]'));

  % (5) Major bump zeroes minor and patch.
  assert_isequal(ngen.version(m, 'bump', 'major'), '2.0.0');
  man = jsondecode(fileread([m, '/module.json']));
  assert_isequal(man.version, '2.0.0');

  % (6) An invalid bump component is rejected.
  msg = '';
  try
    ngen.version(m, 'bump', 'nope');
  catch ex
    msg = ex.identifier;
  end
  assert_istrue(startsWith(msg, 'ngen:invalidBump'));

  % (7) A missing CHANGELOG.md is created on bump.
  delete([m, '/CHANGELOG.md']);
  assert_isfalse(isfile([m, '/CHANGELOG.md']));
  assert_isequal(ngen.version(m, 'bump', 'patch'), '2.0.1');
  assert_istrue(isfile([m, '/CHANGELOG.md']));
  assert_istrue(contains(fileread([m, '/CHANGELOG.md']), '## [2.0.1]'));

  % (8) A non-semver existing version cannot be bumped.
  filewrite([m, '/module.json'], jsonencode(setfield(jsondecode(fileread([m, '/module.json'])), 'version', '2.1')), 'unix');
  msg = '';
  try
    ngen.version(m, 'bump', 'patch');
  catch ex
    msg = ex.identifier;
  end
  assert_istrue(startsWith(msg, 'ngen:invalidVersion'));

  rmdir(destParent, 's');
catch ex
  if isdir(destParent)
    rmdir(destParent, 's');
  end
  rethrow(ex);
end
%=============================================================================
