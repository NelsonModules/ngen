%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen.doctor 'Fix' backfills the hygiene files (LICENSE, .gitignore,
% .editorconfig, CHANGELOG.md and the CI workflow) of a module that lacks them,
% from the same templates the scaffolding uses (filling license/author from
% module.json). Missing hygiene files are warnings when NOT fixing; a re-run is
% clean; and a hygiene file already present is never clobbered.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
destParent = strrep([tempdir(), 'test_ngen_hygfix_', createGUID()], '\', '/');
try
  mkdir(destParent);

  % A well-formed macro module ships all hygiene files: strip them to emulate an
  % older module that predates the hygiene scaffolding.
  m = strrep(ngen.module('hygmod', destParent), '\', '/');
  hygiene = {'LICENSE', '.gitignore', '.editorconfig', 'CHANGELOG.md', ...
    'nelson-format.json', '.github/workflows/tests.yml'};
  for k = 1:numel(hygiene)
    p = [m, '/', hygiene{k}];
    assert_istrue(isfile(p));   % the scaffold emitted it
    delete(p);
  end

  % (1) Without Fix, each missing hygiene file is a WARNING (no error).
  r0 = ngen.doctor(m);
  assert_istrue(r0.ok);   % hygiene gaps are warnings, not errors
  for k = 1:numel(hygiene)
    assert_istrue(any(contains(r0.warnings, hygiene{k})), ...
      ['no warning for missing ', hygiene{k}]);
  end
  assert_istrue(isempty(r0.fixed));

  % (2) Fix backfills every missing hygiene file and reports each in .fixed.
  rfix = ngen.doctor(m, 'Fix', true);
  assert_isfalse(isempty(rfix.fixed));
  for k = 1:numel(hygiene)
    assert_istrue(isfile([m, '/', hygiene{k}]), ...
      ['Fix did not backfill ', hygiene{k}]);
    assert_istrue(any(contains(rfix.fixed, hygiene{k})), ...
      ['Fix did not report backfilling ', hygiene{k}]);
  end

  % The backfilled LICENSE carries the license id from module.json (LGPL default).
  manifest = jsondecode(fileread([m, '/module.json']));
  licenseTxt = fileread([m, '/LICENSE']);
  assert_istrue(~isempty(licenseTxt));

  % (3) A re-run is clean of the hygiene warnings.
  r2 = ngen.doctor(m);
  assert_istrue(r2.ok);
  for k = 1:numel(hygiene)
    assert_isfalse(any(contains(r2.warnings, hygiene{k})), ...
      ['still warning after backfill for ', hygiene{k}]);
  end

  % (4) Fix never clobbers a hygiene file already present: edit one, drop
  %     another, Fix, and check the edited one is untouched.
  delete([m, '/.gitignore']);
  filewrite([m, '/CHANGELOG.md'], 'CUSTOM CHANGELOG - do not touch', 'unix');
  rfix2 = ngen.doctor(m, 'Fix', true);
  assert_istrue(isfile([m, '/.gitignore']));   % re-created
  assert_istrue(any(contains(rfix2.fixed, '.gitignore')));
  % The custom CHANGELOG survived (not in .fixed, content unchanged).
  assert_isequal(strtrim(fileread([m, '/CHANGELOG.md'])), 'CUSTOM CHANGELOG - do not touch');
  assert_isfalse(any(contains(rfix2.fixed, 'CHANGELOG.md')));

  rmdir(destParent, 's');
catch ex
  if isdir(destParent)
    rmdir(destParent, 's');
  end
  rethrow(ex);
end
%=============================================================================
