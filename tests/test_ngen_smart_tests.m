%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen.gateway 'SmartTests' emits a RICH property-based test per builtin (fuzz
% battery + output invariants + determinism) instead of the EmitTests skeleton.
% This toolchain-free test checks the GENERATED SOURCE; the *_build companion
% compiles a real module and runs the generated smart tests against the builtins.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
NAME = 'smartmod';
parent = [tempdir(), 'test_ngen_smart_', createGUID()];
try
  mkdir(parent);
  created = ngen.module(NAME, parent, 'Kind', 'builtin');

  % A signature mixing scalar int / double / logical inputs and a double output.
  F = struct();
  F.NELSON_NAME = [NAME, '_mix'];
  F.NELSON_NAMESPACE = 'Smartmod';
  F.MODULE_NAME = NAME;
  F.SYMBOL = 'mix';
  F.LANGUAGE = 'c';
  F.VARIABLES = struct([]);
  F.VARIABLES(1).NAME = 'A'; F.VARIABLES(1).TYPE = 'int32';   F.VARIABLES(1).MODE = 'input';
  F.VARIABLES(2).NAME = 'B'; F.VARIABLES(2).TYPE = 'double';  F.VARIABLES(2).MODE = 'input';
  F.VARIABLES(3).NAME = 'C'; F.VARIABLES(3).TYPE = 'logical'; F.VARIABLES(3).MODE = 'input';
  F.VARIABLES(4).NAME = 'R'; F.VARIABLES(4).TYPE = 'double';  F.VARIABLES(4).MODE = 'output';

  % --- SmartTests ON: a rich test is written. --------------------------------
  ngen.gateway(F, created, 'SmartTests', true);
  smartFile = [created, '/tests/test_', NAME, '_mix.m'];
  assert_istrue(isfile(smartFile));
  txt = fileread(smartFile);

  % (1) fuzz battery: per-type in-domain values are present.
  assert_istrue(contains(txt, 'battery{1}'));
  assert_istrue(contains(txt, 'intmin(''int32'')'));
  assert_istrue(contains(txt, 'intmax(''int32'')'));
  assert_istrue(contains(txt, 'pi'));      % float battery
  assert_istrue(contains(txt, 'true'));    % logical battery
  assert_istrue(contains(txt, 'false'));
  assert_istrue(contains(txt, 'ngen_smart_cartesian')); % the odometer helper
  assert_istrue(contains(txt, 'try'));                  % no-crash guard

  % (2) output invariants: class and size asserts.
  assert_istrue(contains(txt, ['class(smart_o1), ''double''']));
  assert_istrue(contains(txt, 'assert_isequal(size(smart_o1), [1 1]);'));

  % (3) determinism: isequaln on two calls with the same input.
  assert_istrue(contains(txt, 'isequaln(smart_o1_a, smart_o1_b)'));

  % The builtin is actually called by name.
  assert_istrue(contains(txt, [NAME, '_mix(smart_args{:})']));

  % No unsubstituted template tokens.
  assert_isfalse(contains(txt, '@NGEN_NAME@'));
  assert_isfalse(contains(txt, '@NGEN_MODULE@'));

  % --- SmartTests OFF, EmitTests ON: the skeleton output is UNCHANGED. --------
  G = F; G.NELSON_NAME = [NAME, '_sk']; G.SYMBOL = 'sk';
  ngen.gateway(G, created, 'EmitTests', true);
  skFile = [created, '/tests/test_', NAME, '_sk.m'];
  assert_istrue(isfile(skFile));
  skTxt = fileread(skFile);
  assert_istrue(contains(skTxt, 'Test skeleton for'));
  assert_istrue(contains(skTxt, ['assert_isequal(exist(''', NAME, '_sk''), 5);']));
  % The skeleton must NOT carry the smart machinery.
  assert_isfalse(contains(skTxt, 'battery{1}'));
  assert_isfalse(contains(skTxt, 'ngen_smart_cartesian'));
  assert_isfalse(contains(skTxt, 'isequaln'));

  rmdir(parent, 's');
catch ex
  if isdir(parent)
    rmdir(parent, 's');
  end
  rethrow(ex);
end
%=============================================================================
