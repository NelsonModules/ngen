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
% Isolate every configuration write from the real user preferences by pointing
% NGEN_CONFIG_FILE at a private temp file, restored on exit.
cfgFile = strrep([tempdir(), 'ngen_cfg_', createGUID(), '.json'], '\', '/');
prevCfg = getenv('NGEN_CONFIG_FILE');
setenv('NGEN_CONFIG_FILE', cfgFile);
destParent = strrep([tempdir(), 'test_ngen_cfg_', createGUID()], '\', '/');
restore = onCleanup(@() ngen_test_cfg_cleanup(prevCfg, cfgFile, destParent));
mkdir(destParent);
%=============================================================================
% (1) A pristine (missing-file) configuration reads as an empty struct.
if isfile(cfgFile)
  rmfile(cfgFile);
end
s0 = ngen.config();
assert_istrue(isstruct(s0));
assert_isequal(numel(fieldnames(s0)), 0);
assert_isequal(ngen.config('get', 'Author'), '');
%=============================================================================
% (2) set / get round-trip, and the whole-struct accessor.
ngen.config('set', 'Author', 'Ada Lovelace');
ngen.config('set', 'License', 'BSD-3-Clause');
ngen.config('set', 'Nelson', '>=2.1.0');
assert_isequal(ngen.config('get', 'Author'), 'Ada Lovelace');
assert_isequal(ngen.config('get', 'License'), 'BSD-3-Clause');
assert_isequal(ngen.config('get', 'Nelson'), '>=2.1.0');
s = ngen.config();
assert_isequal(s.Author, 'Ada Lovelace');
assert_isequal(s.License, 'BSD-3-Clause');
assert_isequal(s.Nelson, '>=2.1.0');
%=============================================================================
% (3) Keys are case-insensitive on input but canonicalised on storage.
ngen.config('set', 'author', 'Grace Hopper');
assert_isequal(ngen.config('get', 'AUTHOR'), 'Grace Hopper');
s = ngen.config();
assert_istrue(isfield(s, 'Author'));
%=============================================================================
% (4) An unknown key is rejected.
failed = false;
try
  ngen.config('set', 'Nope', 'x');
catch ex
  failed = true;
  assert_istrue(startsWith(ex.identifier, 'ngen:unknownConfigKey'));
end
assert_istrue(failed);
%=============================================================================
% (5) A scaffold WITHOUT Author/License picks up the configured values.
ngen.config('reset');
ngen.config('set', 'Author', 'Ada Lovelace');
ngen.config('set', 'License', 'BSD-3-Clause');
m = strrep(ngen.module('cfgmod', destParent), '\', '/');
manifest = jsondecode(fileread([m, '/module.json']));
assert_isequal(manifest.license, 'BSD-3-Clause');
assert_isequal(manifest.authors, {'Ada Lovelace'});
% An explicit argument still wins over the configured default.
m2 = strrep(ngen.module('cfgmod2', destParent, 'License', 'MIT'), '\', '/');
manifest2 = jsondecode(fileread([m2, '/module.json']));
assert_isequal(manifest2.license, 'MIT');
assert_isequal(manifest2.authors, {'Ada Lovelace'});
%=============================================================================
% (6) An EMPTY configuration leaves the historical defaults unchanged.
ngen.config('reset');
m3 = strrep(ngen.module('cfgmod3', destParent), '\', '/');
manifest3 = jsondecode(fileread([m3, '/module.json']));
assert_isequal(manifest3.license, 'LGPL-3.0-or-later');
assert_isfalse(isfield(manifest3, 'authors'));
%=============================================================================
% (7) addmacro's file-header SPDX follows the configured License, and stays
%     'LGPL-3.0-or-later' when unset.
ngen.config('set', 'License', 'Apache-2.0');
f = ngen.addmacro(m3, 'cfg_helper');
src = fileread(f);
assert_istrue(contains(src, 'SPDX-License-Identifier: Apache-2.0'));
ngen.config('reset');
f2 = ngen.addmacro(m3, 'cfg_helper2');
src2 = fileread(f2);
assert_istrue(contains(src2, 'SPDX-License-Identifier: LGPL-3.0-or-later'));
%=============================================================================
function ngen_test_cfg_cleanup(prevCfg, cfgFile, destParent)
  setenv('NGEN_CONFIG_FILE', prevCfg);
  if isfile(cfgFile)
    try, rmfile(cfgFile); catch, end
  end
  if isdir(destParent)
    try, rmdir(destParent, 's'); catch, end
  end
end
%=============================================================================
