%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Golden tests: freeze the generator output for a fixed input so any codegen
% drift is caught. The generated artifacts are normalised for volatile bits
% (the per-run ProjectGuid, absolute paths) before a BYTE-FOR-BYTE compare
% against the checked-in references under tests/golden/.
%
% REFRESH THE GOLDENS: when a change to the generator is intended, re-run this
% test with the environment variable NGEN_GOLDEN_UPDATE set to 1, e.g.
%     setenv('NGEN_GOLDEN_UPDATE', '1'); test_run('test_ngen_golden.m')
% which REWRITES the reference files from the current output. Review the diff,
% then commit the updated references. Without that variable a mismatch is a
% hard failure that names the reference to review.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
% Force an EMPTY ngen configuration so the generated output is deterministic
% regardless of any user preference the developer may have set: point
% NGEN_CONFIG_FILE at a path that does not exist (treated as an empty config).
NGEN_PREV_CONFIG = getenv('NGEN_CONFIG_FILE');
setenv('NGEN_CONFIG_FILE', strrep([tempdir(), 'ngen_golden_noconfig_', createGUID(), '.json'], '\', '/'));
restoreConfig = onCleanup(@() setenv('NGEN_CONFIG_FILE', NGEN_PREV_CONFIG));
%=============================================================================
goldenDir = strrep([fileparts(mfilename('fullpathext')), '/golden'], '\', '/');
if ~isdir(goldenDir)
  mkdir(goldenDir);
end
updating = strcmp(getenv('NGEN_GOLDEN_UPDATE'), '1');
fixturesDir = strrep([fileparts(mfilename('fullpathext')), '/../examples/fixtures'], '\', '/');
%=============================================================================
% (1) The gateway Gateway.cpp generated from the adder.h fixture.
work = strrep([tempdir(), 'ngen_golden_', createGUID()], '\', '/');
mkdir(work);
sandbox = '';
try
  D = ngen.fromheader([fixturesDir, '/adder.h'], 'Module', 'goldadd', 'Namespace', 'Goldadd');
  ngen.gateway(D, work);
  gatewayCpp = fileread([work, '/Gateway.cpp']);
  ngen_golden_check(goldenDir, 'gateway_Gateway.cpp.golden', gatewayCpp, updating);

  % The part below needs the Nelson sources.
  skip_testsuite(~isfile([nelsonroot(), '/modules/CMakeLists.txt']), 'Nelson source tree required');
  sandbox = ngen_golden_sandbox();

  % (2) An internal builtin whose sources pull a core header OUTSIDE the fixed
  %     template set, so the emitted vcxproj carries the auto-wired include dir
  %     and ProjectReference (item: inter-module ProjectReference emission). This
  %     directly guards that wiring.
  created = strrep(ngen.coremodule('goldbi', sandbox, 'Kind', 'builtin', 'Core', false), '\', '/');
  filewrite([created, '/builtin/cpp/goldbi_uses_encoding.cpp'], { ...
    '#include "characters_encoding.hpp"', ...
    'void goldbi_uses_encoding_touch(void) {}' });
  F = struct();
  F.NELSON_NAME = 'goldbi_sum'; F.NELSON_NAMESPACE = 'Goldbi'; F.MODULE_NAME = 'goldbi';
  F.SYMBOL = 'sum'; F.LANGUAGE = 'c'; F.VARIABLES = struct([]);
  F.VARIABLES(1).NAME = 'A'; F.VARIABLES(1).TYPE = 'integer'; F.VARIABLES(1).MODE = 'input';
  F.VARIABLES(2).NAME = 'B'; F.VARIABLES(2).TYPE = 'integer'; F.VARIABLES(2).MODE = 'input';
  F.VARIABLES(3).NAME = 'OUTPUT'; F.VARIABLES(3).TYPE = 'integer'; F.VARIABLES(3).MODE = 'output';
  ngen.gateway(F, created);

  vcxproj = ngen_golden_normalize(fileread([created, '/builtin/c/nlsGoldbi_builtin.vcxproj']));
  ngen_golden_check(goldenDir, 'coremodule_builtin.vcxproj.golden', vcxproj, updating);

  cmakeTxt = ngen_golden_normalize(fileread([created, '/CMakeLists.txt']));
  ngen_golden_check(goldenDir, 'coremodule_builtin.CMakeLists.txt.golden', cmakeTxt, updating);

  rmdir(work, 's');
  rmdir(sandbox, 's');
catch ex
  if isdir(work), rmdir(work, 's'); end
  if isdir(sandbox), rmdir(sandbox, 's'); end
  rethrow(ex);
end
%=============================================================================
% Compare CONTENT against goldenDir/NAME byte-for-byte, or rewrite it when
% updating. A trailing-newline-insensitive compare keeps editors from tripping
% the test.
function ngen_golden_check(goldenDir, name, content, updating)
  refPath = [goldenDir, '/', name];
  content = ngen_golden_strip_eol(content);
  if updating || ~isfile(refPath)
    filewrite(refPath, content, 'unix');
    return
  end
  ref = ngen_golden_strip_eol(fileread(refPath));
  assert_istrue(strcmp(content, ref), ['golden mismatch for ', name, ...
    ': the generator output changed. Review the diff; if the change is intended, ', ...
    'refresh with setenv(''NGEN_GOLDEN_UPDATE'',''1'') and re-run.']);
end
%=============================================================================
% Normalise volatile bits before diffing: the per-run ProjectGuid and any
% Windows-drive absolute path (none are expected, but guard anyway).
function txt = ngen_golden_normalize(txt)
  txt = regexprep(txt, '<ProjectGuid>\{[0-9A-Fa-f-]+\}</ProjectGuid>', '<ProjectGuid>@PROJECT_GUID@</ProjectGuid>');
  txt = regexprep(txt, '[A-Za-z]:[\\/][^\n"<>]*', '@ABS_PATH@');
end
%=============================================================================
function txt = ngen_golden_strip_eol(txt)
  txt = strrep(char(txt), [char(13), char(10)], char(10));
  while ~isempty(txt) && (txt(end) == char(10) || txt(end) == char(13))
    txt = txt(1:end - 1);
  end
end
%=============================================================================
function sandbox = ngen_golden_sandbox()
  refRoot = nelsonroot();
  sandbox = [tempdir(), 'ngen_golden_sb_', createGUID()];
  mkdir(sandbox);
  mkdir([sandbox, '/modules']);
  mkdir([sandbox, '/CMake']);
  copyfile([refRoot, '/modules/CMakeLists.txt'], [sandbox, '/modules/CMakeLists.txt']);
  copyfile([refRoot, '/CMake/OptionsConfig.cmake'], [sandbox, '/CMake/OptionsConfig.cmake']);
  copyfile([refRoot, '/modules/modules.m.in'], [sandbox, '/modules/modules.m.in']);
  copyfile([refRoot, '/modules/modules.iss'], [sandbox, '/modules/modules.iss']);
end
%=============================================================================
