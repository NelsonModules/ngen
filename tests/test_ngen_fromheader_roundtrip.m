%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% End-to-end: take a CLEAN C prototype, ngen.fromheader -> DRAFT descriptor ->
% ngen.gateway (always: assert sources are produced without error for the
% unambiguous subset) -> ngen.build (gated on toolchain: compile, load and call).
% For scalars whose MODEs are already unambiguous the draft needs no editing.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
NAME = 'hdrrt';
hdr = [tempdir(), 'test_ngen_hdrrt_', createGUID(), '.h'];
parent = ngen_rt_fwd([tempdir(), 'ngen_hdrrt_', createGUID()]);
loaded = false;
try
  % A single, fully-unambiguous scalar prototype (by-value inputs + return).
  filewrite(hdr, {'double hdrrt_add(double a, double b);'});

  D = ngen.fromheader(hdr, 'Module', NAME, 'Namespace', 'Hdrrt');
  assert_isequal(numel(D), 1);
  assert_isequal(D(1).NELSON_NAME, 'hdrrt_add');
  assert_isequal(D(1).SYMBOL, 'hdrrt_add');
  assert_isequal(numel(D(1).VARIABLES), 3);

  % (1) ALWAYS: ngen.gateway produces sources without error from the draft.
  flat = ngen_rt_fwd([parent, '_flat']);
  mkdir(flat);
  ngen.gateway(D, flat);
  assert_istrue(isfile([flat, '/hdrrt_addBuiltin.cpp']));
  assert_istrue(isfile([flat, '/hdrrt_addBuiltin.hpp']));
  assert_istrue(isfile([flat, '/Gateway.cpp']));
  rmdir(flat, 's');

  % (2) GATED: scaffold a builtin module, author the native symbol matching the
  % generated extern signature, generate, build, load and call.
  mkdir(parent);
  created = ngen_rt_fwd(ngen.module(NAME, parent, 'Kind', 'builtin'));
  % ngen.fromheader reads the C header as an ordinary by-value ABI, so the
  % native symbol is the plain by-value function the header declares.
  filewrite([created, '/builtin/cpp/hdrrt_add.c'], { ...
    'double hdrrt_add(double a, double b)', ...
    '{', ...
    '    return a + b;', ...
    '}' });
  ngen.gateway(D, created);

  try
    artifacts = ngen.build(created);
  catch ex
    if startsWith(ex.identifier, 'ngen:toolchainNotFound')
      rmdir(parent, 's');
      delete(hdr);
      return % toolchain absent: skip the compile cleanly
    end
    rethrow(ex);
  end
  assert_istrue(iscell(artifacts));
  assert_istrue(isfile(artifacts{1}));

  addmodule(created, NAME);
  loaded = true;

  r = hdrrt_add(2, 3);
  assert_isequal(r, 5);

  removemodule(NAME);
  loaded = false;
  rmdir(parent, 's');
  delete(hdr);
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
  if isfile(hdr)
    try
      delete(hdr);
    catch
    end
  end
  rethrow(ex);
end
%=============================================================================
function p = ngen_rt_fwd(p)
  p = strrep(p, '\', '/');
end
%=============================================================================
