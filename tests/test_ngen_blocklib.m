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
NAME = 'myblocks';
destParent = [tempdir(), 'test_ngen_', createGUID()];
try
  mkdir(destParent);
  created = ngen.blocklib(NAME, destParent);
  assert_isequal(created, [destParent, '/', NAME]);
  % Expected nflow plugin tree.
  assert_istrue(isfile([created, '/library.json']));
  assert_istrue(isfile([created, '/', NAME, '.cpp']));
  assert_istrue(isfile([created, '/CMakeLists.txt']));
  assert_istrue(isfile([created, '/blocks.js']));
  % NOT a classic Nelson module: no module.json / loader.m.
  assert_isfalse(isfile([created, '/module.json']));
  assert_isfalse(isfile([created, '/loader.m']));
  % library.json wires the native shared-lib name.
  lib_txt = fileread([created, '/library.json']);
  assert_istrue(contains(lib_txt, '"native": "myblocks"'));
  % The C++ source implements the plugin C ABI.
  cpp_txt = fileread([created, '/', NAME, '.cpp']);
  assert_istrue(contains(cpp_txt, 'nfGetAbiVersion'));
  assert_istrue(contains(cpp_txt, 'NF_PLUGIN_ABI_VERSION'));
  assert_istrue(contains(cpp_txt, 'nfGetBlockHandlers'));
  % No literal @NGEN_NAME@ token must remain anywhere (content or file name).
  ngen_assert_no_token(created);
  rmdir(destParent, 's');
catch ex
  if isdir(destParent)
    rmdir(destParent, 's');
  end
  rethrow(ex);
end
%=============================================================================
function ngen_assert_no_token(root)
  todo = {root};
  while ~isempty(todo)
    d = todo{end};
    todo(end) = [];
    entries = dir(d);
    for k = 1:numel(entries)
      n = entries(k).name;
      if strcmp(n, '.') || strcmp(n, '..')
        continue;
      end
      p = [d, '/', n];
      assert_isfalse(contains(n, '@NGEN_NAME@'));
      if entries(k).isdir
        todo{end + 1} = p;
      else
        assert_isfalse(contains(fileread(p), '@NGEN_NAME@'));
      end
    end
  end
end
%=============================================================================
