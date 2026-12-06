%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% A scaffolded module's help chapter.xml carries the module's own SPDX license
% in <copyright> (matching the chosen 'License'), never the historical
% "SAME AS NELSON SOFTWARE" placeholder nor an unsubstituted @NGEN_LICENSE@
% token. The license is configurable: an explicit 'License' option, and the
% persistent ngen configuration, both flow into <copyright>.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
% Isolate every configuration write from the real user preferences by pointing
% NGEN_CONFIG_FILE at a private temp file, restored on exit.
cfgFile = strrep([tempdir(), 'ngen_cfg_', createGUID(), '.json'], '\', '/');
prevCfg = getenv('NGEN_CONFIG_FILE');
setenv('NGEN_CONFIG_FILE', cfgFile);
destParent = strrep([tempdir(), 'test_ngen_copyright_', createGUID()], '\', '/');
restore = onCleanup(@() ngen_test_copyright_cleanup(prevCfg, cfgFile, destParent));
mkdir(destParent);

% (1) A macro module built with an explicit MIT license: both locales carry
%     the SPDX id of the chosen license.
m = strrep(ngen.module('copymac', destParent, 'Kind', 'macro', 'License', 'MIT'), '\', '/');
for locale = {'en_US', 'fr_FR'}
  chapter = [m, '/help/', locale{1}, '/xml/chapter.xml'];
  assert_istrue(isfile(chapter));
  txt = fileread(chapter);
  assert_istrue(contains(txt, '<copyright>SPDX-License-Identifier: MIT</copyright>'));
  assert_isfalse(contains(txt, 'SAME AS NELSON SOFTWARE'));
  assert_isfalse(contains(txt, '@NGEN_LICENSE@'));
end

% (2) The default license (LGPL-3.0-or-later) flows through for a builtin too.
b = strrep(ngen.module('copybi', destParent, 'Kind', 'builtin'), '\', '/');
chapterB = [b, '/help/en_US/xml/chapter.xml'];
assert_istrue(isfile(chapterB));
txtB = fileread(chapterB);
assert_istrue(contains(txtB, '<copyright>SPDX-License-Identifier: LGPL-3.0-or-later</copyright>'));
assert_isfalse(contains(txtB, 'SAME AS NELSON SOFTWARE'));

% (3) The configured default license (ngen.config) fills <copyright> when no
%     explicit 'License' is passed.
ngen.config('set', 'License', 'Apache-2.0');
c = strrep(ngen.module('copycfg', destParent, 'Kind', 'macro'), '\', '/');
chapterC = [c, '/help/en_US/xml/chapter.xml'];
assert_istrue(isfile(chapterC));
assert_istrue(contains(fileread(chapterC), '<copyright>SPDX-License-Identifier: Apache-2.0</copyright>'));
%=============================================================================
function ngen_test_copyright_cleanup(prevCfg, cfgFile, destParent)
  if isempty(prevCfg)
    unsetenv('NGEN_CONFIG_FILE');
  else
    setenv('NGEN_CONFIG_FILE', prevCfg);
  end
  if isfile(cfgFile)
    rmfile(cfgFile);
  end
  if isdir(destParent)
    rmdir(destParent, 's');
  end
end
%=============================================================================
