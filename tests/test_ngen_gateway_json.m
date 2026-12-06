%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen.gateway accepts, besides a struct array, a path to a single .json
% descriptor file or a directory of .json descriptor files (batch). Assert the
% JSON forms produce byte-identical sources to the struct form.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
root = [tempdir(), 'test_ngen_json_', createGUID()];
try
  mkdir(root);

  F1 = ngen_mk_fun('example_sum', 'sum');
  F2 = ngen_mk_fun('example_diff', 'diff');

  % --- Reference: struct-array form. -------------------------------------
  refDir = [root, '/ref'];
  mkdir(refDir);
  ngen.gateway([F1, F2], refDir);
  assert_istrue(isfile([refDir, '/Gateway.cpp']));

  % --- Single .json file holding both descriptors as an array. -----------
  jsonFile = [root, '/both.json'];
  fid = fopen(jsonFile, 'w'); fwrite(fid, jsonencode([F1, F2])); fclose(fid);
  fileDir = [root, '/fromfile'];
  mkdir(fileDir);
  ngen.gateway(jsonFile, fileDir);
  ngen_assert_same_tree(refDir, fileDir);

  % --- Directory of one-descriptor .json files (batch). ------------------
  batchSrc = [root, '/descriptors'];
  mkdir(batchSrc);
  % Names chosen so sorted order matches [F1, F2] (01_ before 02_).
  fid = fopen([batchSrc, '/01_sum.json'], 'w'); fwrite(fid, jsonencode(F1)); fclose(fid);
  fid = fopen([batchSrc, '/02_diff.json'], 'w'); fwrite(fid, jsonencode(F2)); fclose(fid);
  batchDir = [root, '/frombatch'];
  mkdir(batchDir);
  ngen.gateway(batchSrc, batchDir);
  ngen_assert_same_tree(refDir, batchDir);

  % --- Bad path raises a descriptor identifier. --------------------------
  msg = '';
  try
    ngen.gateway([root, '/no_such.json'], refDir);
  catch ex
    msg = ex.identifier;
  end
  assert_istrue(startsWith(msg, 'ngen:descriptorPathNotFound'));

  % --- Empty descriptor directory raises noDescriptorsFound. -------------
  emptyDir = [root, '/empty'];
  mkdir(emptyDir);
  msg = '';
  try
    ngen.gateway(emptyDir, refDir);
  catch ex
    msg = ex.identifier;
  end
  assert_istrue(startsWith(msg, 'ngen:noDescriptorsFound'));

  rmdir(root, 's');
catch ex
  if isdir(root)
    rmdir(root, 's');
  end
  rethrow(ex);
end
%=============================================================================
function F = ngen_mk_fun(name, symbol)
  F = struct();
  F.NELSON_NAME = name;
  F.NELSON_NAMESPACE = 'Example';
  F.MODULE_NAME = 'example';
  F.SYMBOL = symbol;
  F.LANGUAGE = 'fortran';
  F.VARIABLES = struct([]);
  F.VARIABLES(1).NAME = 'A'; F.VARIABLES(1).TYPE = 'integer'; F.VARIABLES(1).MODE = 'input';
  F.VARIABLES(2).NAME = 'B'; F.VARIABLES(2).TYPE = 'integer'; F.VARIABLES(2).MODE = 'input';
  F.VARIABLES(3).NAME = 'OUTPUT'; F.VARIABLES(3).TYPE = 'integer'; F.VARIABLES(3).MODE = 'output';
end
%=============================================================================
function ngen_assert_same_tree(dirA, dirB)
  entries = dir(dirA);
  for k = 1:numel(entries)
    n = entries(k).name;
    if strcmp(n, '.') || strcmp(n, '..') || entries(k).isdir
      continue;
    end
    a = fileread([dirA, '/', n]);
    b = fileread([dirB, '/', n]);
    assert_isequal(a, b);
  end
end
%=============================================================================
