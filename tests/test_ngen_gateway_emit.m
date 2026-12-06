%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen.gateway 'EmitHelp'/'EmitTests' emit a per-builtin help XML stub and a
% test skeleton into a module layout. Default (off) leaves the output unchanged.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
NAME = 'emitmod';
parent = [tempdir(), 'test_ngen_emit_', createGUID()];
try
  mkdir(parent);

  F = struct();
  F.NELSON_NAME = [NAME, '_foo'];
  F.NELSON_NAMESPACE = 'Emitmod';
  F.MODULE_NAME = NAME;
  F.SYMBOL = 'foo';
  F.LANGUAGE = 'c';
  F.VARIABLES = struct([]);
  F.VARIABLES(1).NAME = 'A'; F.VARIABLES(1).TYPE = 'integer'; F.VARIABLES(1).MODE = 'input';
  F.VARIABLES(2).NAME = 'OUTPUT'; F.VARIABLES(2).TYPE = 'integer'; F.VARIABLES(2).MODE = 'output';
  % Empty on F/G (so they take the description-less stub-template path) but set
  % on H below; all three share the field so [F, G, H] concatenates.
  F.DESCRIPTION = '';
  G = F;
  G.NELSON_NAME = [NAME, '_bar'];
  G.SYMBOL = 'bar';
  % H carries a function DESCRIPTION so its help goes through the rich
  % ngen_builtin_help_xml path.
  H = F;
  H.NELSON_NAME = [NAME, '_baz'];
  H.SYMBOL = 'baz';
  H.DESCRIPTION = 'computes baz.';

  % --- Default (off): a fresh module gets NO per-builtin help/test files. --
  created0 = ngen.module([NAME, '0'], parent, 'Kind', 'builtin');
  F0 = F; F0.NELSON_NAME = [NAME, '0_foo']; F0.MODULE_NAME = [NAME, '0'];
  ngen.gateway(F0, created0);
  assert_isfalse(isfile([created0, '/help/en_US/xml/', NAME, '0_foo.xml']));
  assert_isfalse(isfile([created0, '/tests/test_', NAME, '0_foo.m']));
  % Sources were still generated.
  assert_istrue(isfile([created0, '/builtin/cpp/Gateway.cpp']));

  % --- EmitHelp + EmitTests on a module layout, two builtins. -------------
  created = ngen.module(NAME, parent, 'Kind', 'builtin');
  ngen.gateway([F, G, H], created, 'EmitHelp', true, 'EmitTests', true);

  fooXml = [created, '/help/en_US/xml/', NAME, '_foo.xml'];
  barXml = [created, '/help/en_US/xml/', NAME, '_bar.xml'];
  bazXml = [created, '/help/en_US/xml/', NAME, '_baz.xml'];
  fooTest = [created, '/tests/test_', NAME, '_foo.m'];
  barTest = [created, '/tests/test_', NAME, '_bar.m'];
  assert_istrue(isfile(fooXml));
  assert_istrue(isfile(barXml));
  assert_istrue(isfile(fooTest));
  assert_istrue(isfile(barTest));

  % Content is substituted (keyword = the builtin name, module referenced).
  xmlTxt = fileread(fooXml);
  assert_istrue(contains(xmlTxt, ['<keyword>', NAME, '_foo</keyword>']));
  assert_istrue(contains(xmlTxt, NAME));
  assert_isfalse(contains(xmlTxt, '@NGEN_NAME@'));
  assert_isfalse(contains(xmlTxt, '@NGEN_MODULE@'));
  % <copyright> carries the module SPDX license (default LGPL-3.0-or-later), not
  % the old placeholder nor an unsubstituted token (stub-template path).
  assert_istrue(contains(xmlTxt, '<copyright>SPDX-License-Identifier: LGPL-3.0-or-later</copyright>'));
  assert_isfalse(contains(xmlTxt, 'SAME AS NELSON SOFTWARE'));
  assert_isfalse(contains(xmlTxt, '@NGEN_LICENSE@'));
  % The rich help path (a real DESCRIPTION) carries the same SPDX <copyright>.
  bazTxt = fileread(bazXml);
  assert_istrue(contains(bazTxt, '<copyright>SPDX-License-Identifier: LGPL-3.0-or-later</copyright>'));
  assert_isfalse(contains(bazTxt, 'SAME AS NELSON SOFTWARE'));
  testTxt = fileread(fooTest);
  assert_istrue(contains(testTxt, [NAME, '_foo']));
  assert_isfalse(contains(testTxt, '@NGEN_NAME@'));

  % The module's own tree is intact (sources + pre-existing chapter.xml), and the
  % scaffolded chapter.xml carries the SPDX <copyright> too (both locales).
  assert_istrue(isfile([created, '/builtin/cpp/Gateway.cpp']));
  chapterEn = [created, '/help/en_US/xml/chapter.xml'];
  chapterFr = [created, '/help/fr_FR/xml/chapter.xml'];
  assert_istrue(isfile(chapterEn));
  assert_istrue(contains(fileread(chapterEn), '<copyright>SPDX-License-Identifier: LGPL-3.0-or-later</copyright>'));
  assert_isfalse(contains(fileread(chapterEn), 'SAME AS NELSON SOFTWARE'));
  assert_istrue(contains(fileread(chapterFr), '<copyright>SPDX-License-Identifier: LGPL-3.0-or-later</copyright>'));

  rmdir(parent, 's');
catch ex
  if isdir(parent)
    rmdir(parent, 's');
  end
  rethrow(ex);
end
%=============================================================================
