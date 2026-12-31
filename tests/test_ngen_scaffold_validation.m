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
destParent = [tempdir(), 'test_ngen_', createGUID()];
try
  mkdir(destParent);

  % Invalid NAME (not a valid identifier).
  ngen_assert_error_id('ngen.module(''1bad'', destParent)', ...
    'ngen:invalidNameNameValidIdentifierZa');
  ngen_assert_error_id('ngen.blocklib(''bad-name'', destParent)', ...
    'ngen:invalidNameNameValidIdentifierZa');

  % DESTINATION does not exist.
  ngen_assert_error_id('ngen.module(''ok'', [destParent, ''/does_not_exist''])', ...
    'ngen:existingDirectoryExpected');

  % Invalid Kind.
  ngen_assert_error_id('ngen.module(''ok'', destParent, ''Kind'', ''nope'')', ...
    'ngen:invalidKind');

  % Target already exists -> must not overwrite.
  ngen.module('dup', destParent);
  ngen_assert_error_id('ngen.module(''dup'', destParent)', ...
    'ngen:targetAlreadyExistsTargetAlreadyExistsWill');

  rmdir(destParent, 's');
catch ex
  if isdir(destParent)
    rmdir(destParent, 's');
  end
  rethrow(ex);
end
%=============================================================================
