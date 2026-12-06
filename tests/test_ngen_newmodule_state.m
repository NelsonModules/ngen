%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Headless coverage of the ngen.newmodule GUI conveniences that do NOT need a
% display: the remembered-destination state file and the OS folder opener guard.
% The live uifigure form itself is exercised by a human / a saveas render.
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
% A private folder cannot be added to the path, so the private helpers are
% reached through a copy of that folder in a temporary directory.
here = fileparts(mfilename('fullpathext'));
shim = strrep([tempdir(), 'ngen_private_shim_', createGUID()], '\', '/');
mkdir(shim);
privateDir = [here, '/../functions/+ngen/private'];
helpers = dir([privateDir, '/*.m']);
for k = 1:numel(helpers)
  copyfile([privateDir, '/', helpers(k).name], [shim, '/', helpers(k).name]);
end
addpath(shim);
%=============================================================================
% (1) The state remembers and returns the last destination (round-trip).
previous = ngen_newmodule_state('get');
cleanupRestore = onCleanup(@() ngen_newmodule_state('set', previous));

sample = strrep([tempdir(), 'ngen_state_', createGUID()], '\', '/');
ngen_newmodule_state('set', sample);
assert_isequal(ngen_newmodule_state('get'), sample);

% A second set overwrites the first.
sample2 = strrep([tempdir(), 'ngen_state2_', createGUID()], '\', '/');
ngen_newmodule_state('set', sample2);
assert_isequal(ngen_newmodule_state('get'), sample2);
%=============================================================================
% (2) The folder opener never throws and returns false for a missing directory.
missing = strrep([tempdir(), 'ngen_absent_', createGUID()], '\', '/');
assert_isfalse(isdir(missing));
ok = ngen_open_folder(missing);
assert_istrue(islogical(ok));
assert_isfalse(ok);

% An empty argument is also a safe false.
assert_isfalse(ngen_open_folder(''));
%=============================================================================
% Restore the previous state while the helpers are still on the path.
clear('cleanupRestore');
rmpath(shim);
rmdir(shim, 's');
%=============================================================================
