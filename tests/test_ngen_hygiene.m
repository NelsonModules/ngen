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
destParent = strrep([tempdir(), 'test_ngen_', createGUID()], '\', '/');
try
  mkdir(destParent);

  % (1) A MIT macro module carries all the hygiene files, filled in.
  m = strrep(ngen.module('hygmac', destParent, 'Kind', 'macro', ...
    'License', 'MIT', 'Author', 'Jane Doe', 'Version', '2.3.4'), '\', '/');
  assert_istrue(isfile([m, '/LICENSE']));
  lic = fileread([m, '/LICENSE']);
  assert_istrue(contains(lic, 'MIT License'));
  assert_istrue(contains(lic, 'Jane Doe'));
  assert_isfalse(contains(lic, '@NGEN_'));
  c = clock();
  assert_istrue(contains(lic, sprintf('%d', floor(c(1)))));

  assert_istrue(isfile([m, '/CHANGELOG.md']));
  chg = fileread([m, '/CHANGELOG.md']);
  assert_istrue(contains(chg, 'Keep a Changelog'));
  assert_istrue(contains(chg, '2.3.4'));
  assert_isfalse(contains(chg, '@NGEN_'));

  assert_istrue(isfile([m, '/.gitignore']));
  assert_istrue(contains(fileread([m, '/.gitignore']), 'bin/'));

  assert_istrue(isfile([m, '/.editorconfig']));
  assert_istrue(contains(fileread([m, '/.editorconfig']), 'charset = utf-8'));

  % nelson-format.json: valid JSON with the expected defaults for a module.
  assert_istrue(isfile([m, '/nelson-format.json']));
  fmt = jsondecode(fileread([m, '/nelson-format.json']));
  assert_isequal(fmt.indentSize, 2);
  assert_istrue(fmt.fullFormat);
  assert_istrue(fmt.includeSubfolders);
  assert_istrue(isempty(fmt.excludePathContains));

  wf = [m, '/.github/workflows/tests.yml'];
  assert_istrue(isfile(wf));
  wft = fileread(wf);
  assert_istrue(contains(wft, 'name: tests'));
  assert_istrue(contains(wft, 'test_run'));
  assert_isfalse(contains(wft, '@NGEN_'));

  % (2) The default license (LGPL-3.0-or-later) writes the GNU LGPL text and no
  %     NOTICE file.
  d = strrep(ngen.module('hygdef', destParent), '\', '/');
  assert_istrue(contains(fileread([d, '/LICENSE']), 'GNU LESSER GENERAL PUBLIC LICENSE'));
  assert_isfalse(isfile([d, '/NOTICE']));

  % (3) Apache-2.0 writes the Apache text AND a NOTICE.
  a = strrep(ngen.module('hygapa', destParent, 'License', 'Apache-2.0', 'Author', 'Acme'), '\', '/');
  alic = fileread([a, '/LICENSE']);
  assert_istrue(contains(alic, 'Apache License'));
  assert_istrue(contains(alic, 'Acme'));
  assert_istrue(isfile([a, '/NOTICE']));
  assert_istrue(contains(fileread([a, '/NOTICE']), 'Acme'));

  % (4) BSD-3-Clause and GPL-3.0-or-later select the right text.
  b = strrep(ngen.module('hygbsd', destParent, 'License', 'BSD-3-Clause'), '\', '/');
  assert_istrue(contains(fileread([b, '/LICENSE']), 'BSD 3-Clause License'));
  g = strrep(ngen.module('hyggpl', destParent, 'License', 'GPL-3.0-or-later'), '\', '/');
  glic = fileread([g, '/LICENSE']);
  assert_istrue(contains(glic, 'GNU GENERAL PUBLIC LICENSE'));
  assert_isfalse(contains(glic, 'LESSER'));

  % (5) A builtin module gets the hygiene files too.
  bi = strrep(ngen.module('hygbi', destParent, 'Kind', 'builtin', 'License', 'MIT'), '\', '/');
  assert_istrue(isfile([bi, '/LICENSE']));
  assert_istrue(isfile([bi, '/CHANGELOG.md']));
  assert_istrue(isfile([bi, '/.github/workflows/tests.yml']));

  % (6) DryRun lists the hygiene files without writing anything.
  planned = ngen.module('hygdry', destParent, 'License', 'Apache-2.0', 'DryRun', true);
  dt = strrep([destParent, '/hygdry'], '\', '/');
  assert_isfalse(isdir(dt));
  assert_istrue(any(strcmp(planned, [dt, '/LICENSE'])));
  assert_istrue(any(strcmp(planned, [dt, '/CHANGELOG.md'])));
  assert_istrue(any(strcmp(planned, [dt, '/.editorconfig'])));
  assert_istrue(any(strcmp(planned, [dt, '/nelson-format.json'])));
  assert_istrue(any(strcmp(planned, [dt, '/.github/workflows/tests.yml'])));
  assert_istrue(any(strcmp(planned, [dt, '/NOTICE'])));
  for k = 1:numel(planned)
    assert_isfalse(contains(planned{k}, '@NGEN_'));
    assert_isfalse(strcmp(planned{k}(max(1, end-2):end), '.in'));
  end

  rmdir(destParent, 's');
catch ex
  if isdir(destParent)
    rmdir(destParent, 's');
  end
  rethrow(ex);
end
%=============================================================================
