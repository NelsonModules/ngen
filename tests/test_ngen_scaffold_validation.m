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
destParent = [tempdir(), 'test_ngen_', createGUID()];
try
  mkdir(destParent);

  % Invalid NAME (not a valid identifier).
  asserts.checkerror('ngen.module(''1bad'', destParent)', ...
    'NAME must be a valid identifier ([A-Za-z_][A-Za-z0-9_]*).');
  asserts.checkerror('ngen.blocklib(''bad-name'', destParent)', ...
    'NAME must be a valid identifier ([A-Za-z_][A-Za-z0-9_]*).');

  % DESTINATION does not exist.
  asserts.checkerror('ngen.module(''ok'', [destParent, ''/does_not_exist''])', ...
    'an existing directory expected.');

  % Invalid Kind.
  asserts.checkerror('ngen.module(''ok'', destParent, ''Kind'', ''nope'')', ...
    'Kind must be ''macro'' or ''builtin''.');

  % Target already exists -> must not overwrite.
  ngen.module('dup', destParent);
  asserts.checkerror('ngen.module(''dup'', destParent)', ...
    'target already exists (will not overwrite).');

  rmdir(destParent, 's');
catch ex
  if isdir(destParent)
    rmdir(destParent, 's');
  end
  rethrow(ex);
end
%=============================================================================
