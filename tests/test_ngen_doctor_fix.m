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
destParent = strrep([tempdir(), 'test_ngen_doctor_fix_', createGUID()], '\', '/');
try
  mkdir(destParent);

  % A well-formed macro module, then broken in several safely-repairable ways.
  m = strrep(ngen.module('fixme', destParent), '\', '/');

  % (a) remove loader.m (a hard error);
  delete([m, '/loader.m']);
  % (b) drop the required "version" field from module.json (a hard error);
  filewrite([m, '/module.json'], jsonencode(struct('module', 'fixme', 'title', 'fixme')), 'unix');
  % (c) remove the tests/ and help/ directories (warnings).
  rmdir([m, '/tests'], 's');
  rmdir([m, '/help'], 's');

  % Baseline: the breakage is reported.
  r0 = ngen.doctor(m);
  assert_isfalse(r0.ok);
  assert_istrue(any(contains(r0.errors, 'loader.m is missing.')));
  assert_istrue(any(contains(r0.errors, 'version')));
  assert_istrue(any(contains(r0.warnings, 'tests/')));
  assert_istrue(any(contains(r0.warnings, 'help/')));
  assert_istrue(isfield(r0, 'fixed'));
  assert_istrue(isempty(r0.fixed));

  % Fix: repair everything safely repairable and report what was done.
  rfix = ngen.doctor(m, 'Fix', true);
  assert_istrue(isfield(rfix, 'fixed'));
  assert_isfalse(isempty(rfix.fixed));
  assert_istrue(any(contains(rfix.fixed, 'loader.m')));
  assert_istrue(any(contains(rfix.fixed, 'module.json')));
  assert_istrue(any(contains(rfix.fixed, 'tests/')));
  assert_istrue(any(contains(rfix.fixed, 'help/')));

  % The repairs actually landed on disk.
  assert_istrue(isfile([m, '/loader.m']));
  assert_istrue(isdir([m, '/tests']));
  assert_istrue(isdir([m, '/help']));
  loader_txt = fileread([m, '/loader.m']);
  assert_istrue(contains(loader_txt, '''fixme'''));
  manifest = jsondecode(fileread([m, '/module.json']));
  assert_istrue(isfield(manifest, 'version'));
  assert_istrue(isfield(manifest, 'title'));

  % A second doctor run is clean of the fixed items.
  r2 = ngen.doctor(m);
  assert_istrue(r2.ok);
  assert_isfalse(any(contains(r2.errors, 'loader.m is missing.')));
  assert_isfalse(any(contains(r2.errors, 'version')));
  assert_isfalse(any(contains(r2.warnings, 'tests/')));
  assert_isfalse(any(contains(r2.warnings, 'help/')));

  % A block library is never auto-repaired: 'Fix' leaves .fixed empty.
  lib = strrep(ngen.blocklib('fixlib', destParent), '\', '/');
  delete([lib, '/loader.m']);
  rlib = ngen.doctor(lib, 'Fix', true);
  assert_istrue(isfield(rlib, 'fixed'));
  assert_istrue(isempty(rlib.fixed));

  rmdir(destParent, 's');
catch ex
  if isdir(destParent)
    rmdir(destParent, 's');
  end
  rethrow(ex);
end
%=============================================================================
