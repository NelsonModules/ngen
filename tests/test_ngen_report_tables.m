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
destParent = strrep([tempdir(), 'test_ngen_', createGUID()], '\', '/');
try
  mkdir(destParent);
  m = strrep(ngen.module('rptmod', destParent), '\', '/');

  % (1) doctor: nargout>0 returns the struct (unchanged); nargout==0 prints a
  %     compact pass/fail summary.
  r = ngen.doctor(m);
  assert_istrue(isstruct(r));
  assert_istrue(r.ok);
  assert_istrue(isfield(r, 'errors') && isfield(r, 'warnings') && isfield(r, 'fixed'));
  txt = evalc('ngen.doctor(m);');
  assert_istrue(contains(txt, 'ngen.doctor:'));
  assert_istrue(contains(txt, 'OK'));
  assert_isfalse(contains(txt, 'struct with fields'));

  % (2) doctor on a broken module: the compact summary lists the error.
  delete([m, '/loader.m']);
  txt = evalc('ngen.doctor(m);');
  assert_istrue(contains(txt, 'FAILED'));
  assert_istrue(contains(txt, '[error]'));

  % (3) lint: same pattern on a clean module.
  m2 = strrep(ngen.module('rptlint', destParent), '\', '/');
  rl = ngen.lint(m2);
  assert_istrue(isstruct(rl));
  assert_istrue(rl.ok);
  txt = evalc('ngen.lint(m2);');
  assert_istrue(contains(txt, 'ngen.lint:'));
  assert_istrue(contains(txt, 'OK'));
  assert_isfalse(contains(txt, 'struct with fields'));

  % (4) selftest: nargout>0 returns the struct unchanged; nargout==0 prints a
  %     per-example table (and the existing summary line).
  rep = ngen.selftest('Build', false);
  assert_istrue(isstruct(rep));
  assert_istrue(isfield(rep, 'results'));
  assert_isequal(rep.failed, 0);
  txt = evalc('ngen.selftest(''Build'', false);');
  assert_istrue(contains(txt, 'ngen.selftest:'));
  assert_istrue(contains(txt, '[ ok ]') || contains(txt, '[skip]'));

  rmdir(destParent, 's');
catch ex
  if isdir(destParent)
    rmdir(destParent, 's');
  end
  rethrow(ex);
end
%=============================================================================
