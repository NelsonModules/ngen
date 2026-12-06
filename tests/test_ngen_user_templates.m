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
root = strrep([tempdir(), 'test_ngen_', createGUID()], '\', '/');
loaded = false;
try
  tdir = [root, '/mytemplates'];
  dest = [root, '/out'];
  mkdir([tdir, '/macro/functions']);
  mkdir([tdir, '/macro/etc']);
  mkdir(dest);

  % A minimal, custom 'macro' template with an identifiable marker.
  filewrite([tdir, '/macro/module.json.in'], { ...
    '{', ...
    '  "title": "@NGEN_NAME@",', ...
    '  "version": "9.9.9",', ...
    '  "custom_template_marker": "NGEN_CUSTOM_TEMPLATE",', ...
    '  "builtin": false', ...
    '}' });
  filewrite([tdir, '/macro/loader.m.in'], { ...
    '% SPDX-License-Identifier: LGPL-3.0-or-later', ...
    'addmodule(fileparts(nfilename(''fullpath'')), ''@NGEN_NAME@'');' });
  filewrite([tdir, '/macro/etc/startup.m.in'], { ...
    '% SPDX-License-Identifier: LGPL-3.0-or-later', ...
    'addpath([modulepath(''@NGEN_NAME@''), ''/functions''], ''-frozen'');' });
  filewrite([tdir, '/macro/etc/finish.m.in'], { ...
    '% SPDX-License-Identifier: LGPL-3.0-or-later', ...
    'rmpath([modulepath(''@NGEN_NAME@''), ''/functions'']);' });
  filewrite([tdir, '/macro/functions/@NGEN_NAME@_marker.m.in'], { ...
    '% SPDX-License-Identifier: LGPL-3.0-or-later', ...
    'function s = @NGEN_NAME@_marker()', '  s = ''CUSTOM_OK'';', 'end' });

  % (1) Generating from the user template yields the custom content.
  created = strrep(ngen.module('mymod', dest, 'TemplateDir', tdir), '\', '/');
  assert_isequal(created, [dest, '/mymod']);
  mj = fileread([created, '/module.json']);
  assert_istrue(contains(mj, 'NGEN_CUSTOM_TEMPLATE'));
  assert_istrue(contains(mj, '"title": "mymod"'));
  assert_istrue(contains(mj, '9.9.9'));
  assert_istrue(isfile([created, '/functions/mymod_marker.m']));

  % (2) ngen.templates lists both embedded and user templates, labeled.
  names = ngen.templates('TemplateDir', tdir);
  assert_istrue(any(strcmp(names, 'macro [user]')));
  assert_istrue(any(strcmp(names, 'macro [embedded]')));
  % No option -> unchanged plain embedded list.
  plain = ngen.templates();
  assert_istrue(any(strcmp(plain, 'macro')));
  assert_isfalse(any(contains(plain, '[user]')));

  % (3) A kind absent from the user tree falls back to the embedded template.
  createdBi = strrep(ngen.module('bmod', dest, 'TemplateDir', tdir, 'Kind', 'builtin'), '\', '/');
  bj = fileread([createdBi, '/module.json']);
  assert_istrue(contains(bj, '"builtin": true'));
  assert_isfalse(contains(bj, 'NGEN_CUSTOM_TEMPLATE'));

  % (4) The custom-templated module loads and its marker function is callable.
  run([created, '/loader.m']);
  loaded = true;
  assert_istrue(ismodule('mymod'));
  run([created, '/etc/startup.m']);
  assert_isequal(mymod_marker(), 'CUSTOM_OK');
  run([created, '/etc/finish.m']);
  removemodule('mymod');
  loaded = false;

  rmdir(root, 's');
catch ex
  if loaded && ismodule('mymod')
    removemodule('mymod');
  end
  if isdir(root)
    rmdir(root, 's');
  end
  rethrow(ex);
end
%=============================================================================
