%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen.addmacro 'Arguments' (opt-in): emit a typed macro stub whose inputs are
% validated by a generated 'arguments ... end' block. Omitting 'Arguments' keeps
% the historical varargin stub byte-identical.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
addpath([fileparts(mfilename('fullpathext')), '/helpers']);
%=============================================================================
NAME = 'argmod';
destParent = [tempdir(), 'ngen_argblk_', createGUID()];
loaded = false;
try
  mkdir(destParent);
  created = ngen.module(NAME, destParent, 'Kind', 'macro');

  % (1) Default (no Arguments) is unchanged: the varargin stub.
  plain = ngen.addmacro(created, 'plain_fun');
  src = fileread(plain);
  assert_istrue(contains(src, 'function varargout = plain_fun(varargin)'));
  assert_isfalse(contains(src, 'arguments'));

  % (2) Opt-in Arguments -> a well-formed arguments block with named params.
  % Build the spec as a flat struct array assigned element-by-element, avoiding
  % the nested struct-array growth field-propagation quirk.
  A = struct('NAME', {}, 'SIZE', {}, 'TYPE', {}, 'VALIDATORS', {}, 'DEFAULT', {});
  A(1) = struct('NAME', 'x',    'SIZE', [1 1], 'TYPE', 'double', 'VALIDATORS', {{'mustBePositive'}}, 'DEFAULT', []);
  A(2) = struct('NAME', 'name', 'SIZE', [],    'TYPE', 'char',   'VALIDATORS', {{}},                 'DEFAULT', '''hi''');
  typed = ngen.addmacro(created, 'typed_fun', 'Arguments', A);
  tsrc = fileread(typed);

  assert_istrue(contains(tsrc, 'function varargout = typed_fun(x, name)'));
  assert_istrue(contains(tsrc, 'arguments'));
  assert_istrue(contains(tsrc, 'x (1,1) double {mustBePositive}'));
  assert_istrue(contains(tsrc, 'name char = ''hi'''));
  assert_istrue(contains(tsrc, 'end'));
  assert_istrue(contains(tsrc, 'nargoutchk(0, 1);'));

  % (3) The typed stub loads and runs, and its validators are enforced.
  run([created, '/loader.m']);
  loaded = true;
  assert_istrue(ismodule(NAME));
  run([created, '/etc/startup.m']);
  assert_istrue(isempty(typed_fun(3)));      % passes validation
  bad = false;
  try
    typed_fun(-1);                           % fails mustBePositive
  catch
    bad = true;
  end
  assert_istrue(bad);
  run([created, '/etc/finish.m']);
  removemodule(NAME);
  loaded = false;

  % (4) A malformed spec is rejected with the public identifier.
  ngen_assert_error_id('ngen.addmacro(created, ''bad_fun'', ''Arguments'', struct(''NOPE'', 1))', ...
    'ngen:invalidArgumentsArgumentsStructHaveName');

  rmdir(destParent, 's');
catch ex
  if loaded && ismodule(NAME)
    removemodule(NAME);
  end
  if isdir(destParent)
    rmdir(destParent, 's');
  end
  rethrow(ex);
end
%=============================================================================
