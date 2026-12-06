%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Generate SMART, property-based tests for a builtin with ngen.gateway's
% 'SmartTests' option (no compilation).
%
% Unlike the 'EmitTests' skeleton (which only checks the builtin exists), a
% smart test actually CALLS the builtin once the module is built and loaded to:
%   1. fuzz a battery of valid in-domain inputs derived from each argument TYPE
%      and assert the call does not crash;
%   2. assert the output class and shape (the invariants);
%   3. assert determinism (same input -> isequaln).
% This demo only GENERATES the test and shows its source; running it for real
% needs a toolchain (see wrap_a_c_library.m).
%=============================================================================
if ~ismodule('ngen')
  run([fileparts(mfilename('fullpathext')), '/../loader.m']);
end
%=============================================================================
disp('=== ngen demo: generate smart, property-based builtin tests ===');

NAME = 'mathbox';
parent = [tempdir(), createGUID()];
mkdir(parent);
try
  % Scaffold the builtin container.
  created = ngen.module(NAME, parent, 'Kind', 'builtin');

  % Describe a scalar builtin: R = scale(X, K).
  F = struct();
  F.NELSON_NAME = 'mathbox_scale';
  F.NELSON_NAMESPACE = 'Mathbox';
  F.MODULE_NAME = NAME;
  F.SYMBOL = 'scale';
  F.LANGUAGE = 'c';
  F.VARIABLES = struct([]);
  F.VARIABLES(1).NAME = 'X'; F.VARIABLES(1).TYPE = 'double'; F.VARIABLES(1).MODE = 'input';
  F.VARIABLES(2).NAME = 'K'; F.VARIABLES(2).TYPE = 'double'; F.VARIABLES(2).MODE = 'input';
  F.VARIABLES(3).NAME = 'R'; F.VARIABLES(3).TYPE = 'double'; F.VARIABLES(3).MODE = 'output';

  % Generate the wrappers + gateway AND a rich property-based test.
  ngen.gateway(F, created, 'SmartTests', true);

  smartTest = [created, '/tests/test_mathbox_scale.m'];
  disp(['Generated smart test at: ', strrep(smartTest, '\', '/')]);
  disp('--- generated tests/test_mathbox_scale.m ---');
  disp(fileread(smartTest));

  rmdir(parent, 's');
catch e
  if isdir(parent)
    try, rmdir(parent, 's'); catch, end
  end
  rethrow(e);
end
disp('=== demo done ===');
%=============================================================================
