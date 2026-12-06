%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Functional test for ngen.build (the build-loop closer), both kinds:
%   (1) scaffold a builtin module, author a native symbol, ngen.gateway the
%       wrapper, then ngen.build -> assert the returned gateway library exists,
%       load the module and CALL the builtin (native computation ran);
%   (2) scaffold an nflow block plugin, then ngen.build -> assert the returned
%       plugin library exists next to library.json.
%
% Gated: ngen.build raises ngen:toolchainNotFound when cmake or the
% Nelson import libraries are absent; the test then skips cleanly (returns).
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
% nothingToBuild on a directory with no descriptor.
emptyDir = ngen_bfwd([tempdir(), 'ngen_build_empty_', createGUID()]);
mkdir(emptyDir);
msg = '';
try
  ngen.build(emptyDir);
catch ex
  msg = ex.identifier;
end
rmdir(emptyDir, 's');
assert_istrue(startsWith(msg, 'ngen:nothingToBuild'));
%=============================================================================
% (1) builtin module: generate -> build -> load -> call.
NAME = 'bldadd';
parent = ngen_bfwd([tempdir(), 'ngen_build_b_', createGUID()]);
loaded = false;
try
  mkdir(parent);
  created = ngen_bfwd(ngen.module(NAME, parent, 'Kind', 'builtin'));
  filewrite([created, '/builtin/cpp/c_add.c'], { ...
    'int c_add(const int *A, const int *B, int *R)', ...
    '{', ...
    '    *R = *A + *B;', ...
    '    return 0;', ...
    '}' });
  F = struct();
  F.NELSON_NAME = [NAME, '_add'];
  F.NELSON_NAMESPACE = 'Bldadd';
  F.MODULE_NAME = NAME;
  F.SYMBOL = 'c_add';
  F.LANGUAGE = 'c';
  F.VARIABLES = struct([]);
  F.VARIABLES(1).NAME = 'A'; F.VARIABLES(1).TYPE = 'integer'; F.VARIABLES(1).MODE = 'input';
  F.VARIABLES(2).NAME = 'B'; F.VARIABLES(2).TYPE = 'integer'; F.VARIABLES(2).MODE = 'input';
  F.VARIABLES(3).NAME = 'R'; F.VARIABLES(3).TYPE = 'integer'; F.VARIABLES(3).MODE = 'output';
  ngen.gateway(F, created);

  try
    artifacts = ngen.build(created);
  catch ex
    if startsWith(ex.identifier, 'ngen:toolchainNotFound')
      rmdir(parent, 's');
      return % toolchain absent: skip cleanly
    end
    rethrow(ex);
  end

  assert_istrue(iscell(artifacts));
  assert_isequal(numel(artifacts), 1);
  assert_istrue(isfile(artifacts{1}));

  addmodule(created, NAME);
  loaded = true;
  R = bldadd_add(int32(2), int32(3));
  assert_isequal(class(R), 'int32');
  assert_isequal(double(R), 5);
  removemodule(NAME);
  loaded = false;
  rmdir(parent, 's');
catch ex
  if loaded
    try
      removemodule(NAME);
    catch
    end
  end
  if isdir(parent)
    try
      rmdir(parent, 's');
    catch
    end
  end
  rethrow(ex);
end
%=============================================================================
% (2) nflow block plugin: generate -> build -> plugin library exists.
NFNAME = 'bldgain';
nfparent = ngen_bfwd([tempdir(), 'ngen_build_nf_', createGUID()]);
try
  mkdir(nfparent);
  nfcreated = ngen_bfwd(ngen.blocklib(NFNAME, nfparent));

  try
    nfartifacts = ngen.build(nfcreated);
  catch ex
    if startsWith(ex.identifier, 'ngen:toolchainNotFound')
      rmdir(nfparent, 's');
      return % toolchain absent: skip cleanly
    end
    rethrow(ex);
  end

  assert_istrue(iscell(nfartifacts));
  assert_isequal(numel(nfartifacts), 1);
  assert_istrue(isfile(nfartifacts{1}));
  rmdir(nfparent, 's');
catch ex
  if isdir(nfparent)
    try
      rmdir(nfparent, 's');
    catch
    end
  end
  rethrow(ex);
end
%=============================================================================
function p = ngen_bfwd(p)
  p = strrep(p, '\', '/');
end
%=============================================================================
