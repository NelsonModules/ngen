%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% The graphical wizard (Gui true) needs a display and a human, so it is not
% exercised here. This test drives the headless core (Gui false), which the
% wizard calls once the fields are collected.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
% macro module
d1 = ngen_newmodule_sandbox();
r1 = ngen.newmodule('Gui', false, 'Destination', d1, 'Name', 'demo_macro', ...
  'Title', 'Demo Macro', 'Summary', 'A demo macro module.', 'Version', '2.3.4', ...
  'Nelson', '>=2.0.0', 'License', 'MIT', 'Kind', 'macro', ...
  'Keywords', {'demo', 'sample'}, 'Force', true);
assert_istrue(r1.created);
assert_isequal(r1.path, [d1, '/demo_macro']);
assert_istrue(isdir(r1.path));
assert_istrue(isfile([r1.path, '/module.json']));
assert_istrue(isfile([r1.path, '/loader.m']));
rep1 = ngen.doctor(r1.path);
assert_istrue(isempty(rep1.errors));
assert_istrue(nmm('validate', r1.path));
mj1 = jsondecode(fileread([r1.path, '/module.json']));
assert_isequal(mj1.module, 'demo_macro');
assert_isequal(mj1.version, '2.3.4');
assert_isequal(mj1.builtin, false);
rmdir(d1, 's');
%=============================================================================
% builtin module
d2 = ngen_newmodule_sandbox();
r2 = ngen.newmodule('Gui', false, 'Destination', d2, 'Name', 'demo_builtin', ...
  'Title', 'Demo Builtin', 'Version', '1.5.0', 'Kind', 'builtin', ...
  'License', 'LGPL-3.0-or-later', 'Force', true);
assert_istrue(r2.created);
assert_isequal(r2.path, [d2, '/demo_builtin']);
rep2 = ngen.doctor(r2.path);
assert_istrue(isempty(rep2.errors));
assert_istrue(nmm('validate', r2.path));
mj2 = jsondecode(fileread([r2.path, '/module.json']));
assert_isequal(mj2.module, 'demo_builtin');
assert_isequal(mj2.builtin, true);
rmdir(d2, 's');
%=============================================================================
% defaults are filled: title falls back to the module name, platforms to all
d3 = ngen_newmodule_sandbox();
r3 = ngen.newmodule('Gui', false, 'Destination', d3, 'Name', 'demo_defaults', ...
  'Kind', 'macro', 'Force', true);
mj3 = jsondecode(fileread([r3.path, '/module.json']));
assert_isequal(mj3.title, 'demo_defaults');
assert_isequal(mj3.version, '1.0.0');
assert_istrue(any(strcmp(mj3.platforms, 'all')));
rmdir(d3, 's');
%=============================================================================
function sandbox = ngen_newmodule_sandbox()
  sandbox = [tempdir(), 'ngen_newmodule_', createGUID()];
  mkdir(sandbox);
end
%=============================================================================
