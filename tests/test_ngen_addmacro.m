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
addpath([fileparts(mfilename('fullpathext')), '/helpers']);
%=============================================================================
NAME = 'mymod';
destParent = [tempdir(), 'test_ngen_', createGUID()];
loaded = false;
try
  mkdir(destParent);
  created = ngen.module(NAME, destParent);

  % The default scaffold (no 'I18n') is localization-free: no i18n block in the
  % startup script and no locale directory. addmacro operates on that base tree.
  assert_isfalse(contains(fileread([created, '/etc/startup.m']), 'i18nHelpers'));
  assert_isfalse(isdir([created, '/locale']));

  % (1) Flat layout: the generated macro module has no package, so the new
  % function lands directly under functions/.
  fpath = ngen.addmacro(created, 'do_something');
  assert_isequal(fpath, [created, '/functions/do_something.m']);
  assert_istrue(isfile(fpath));
  src = fileread(fpath);
  assert_istrue(contains(src, 'function varargout = do_something(varargin)'));

  % Adding the same function again is refused.
  ngen_assert_error_id('ngen.addmacro(created, ''do_something'')', ...
    'ngen:targetAlreadyExistsFunctionNameAlreadyExists');

  % (2) Package layout: a functions/+PKG package named after the module is
  % preferred, so the function joins the package.
  pkgDir = [created, '/functions/+', NAME];
  mkdir(pkgDir);
  fpath2 = ngen.addmacro(created, 'packaged');
  assert_isequal(fpath2, [pkgDir, '/packaged.m']);
  assert_istrue(isfile(fpath2));

  % (3) The generated module still loads and the new flat function is callable.
  run([created, '/loader.m']);
  loaded = true;
  assert_istrue(ismodule(NAME));
  run([created, '/etc/startup.m']);
  assert_istrue(isempty(do_something()));
  run([created, '/etc/finish.m']);
  removemodule(NAME);
  loaded = false;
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
