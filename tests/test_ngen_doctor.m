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

  % (1) A well-formed macro module passes.
  m = strrep(ngen.module('goodmac', destParent), '\', '/');
  r = ngen.doctor(m);
  assert_istrue(isstruct(r));
  assert_istrue(r.ok);
  assert_istrue(isempty(r.errors));

  % (2) A well-formed builtin module (with a generated Gateway.cpp) passes.
  b = strrep(ngen.module('goodbi', destParent, 'Kind', 'builtin'), '\', '/');
  F = struct();
  F.NELSON_NAME = 'goodbi_add'; F.NELSON_NAMESPACE = 'Goodbi'; F.MODULE_NAME = 'goodbi';
  F.SYMBOL = 'c_add'; F.LANGUAGE = 'c'; F.VARIABLES = struct([]);
  F.VARIABLES(1).NAME = 'A'; F.VARIABLES(1).TYPE = 'integer'; F.VARIABLES(1).MODE = 'input';
  F.VARIABLES(2).NAME = 'R'; F.VARIABLES(2).TYPE = 'integer'; F.VARIABLES(2).MODE = 'output';
  ngen.gateway(F, b);
  rb = ngen.doctor(b);
  assert_istrue(rb.ok);
  assert_istrue(isempty(rb.errors));

  % (3) A well-formed nflow block library passes.
  lib = strrep(ngen.blocklib('goodlib', destParent), '\', '/');
  rl = ngen.doctor(lib);
  assert_istrue(rl.ok);
  assert_istrue(isempty(rl.errors));

  % (4) No manifest at all -> not a module or library.
  empty = [destParent, '/empty'];
  mkdir(empty);
  re = ngen.doctor(empty);
  assert_isfalse(re.ok);
  assert_istrue(any(contains(re.errors, 'module.json')));

  % (5) A module missing loader.m is reported.
  delete([m, '/loader.m']);
  rm = ngen.doctor(m);
  assert_isfalse(rm.ok);
  assert_istrue(any(contains(rm.errors, 'loader.m is missing.')));

  % (6) An invalid library.json: missing "format" and a block missing "phases".
  badlib = [destParent, '/badlib'];
  mkdir(badlib);
  filewrite([badlib, '/library.json'], { ...
    '{', ...
    '  "id": "bad",', ...
    '  "title": "Bad",', ...
    '  "version": "1.0.0",', ...
    '  "native": "bad",', ...
    '  "blocks": [', ...
    '    { "type": "b1", "label": "B1", "inputs": [ { "x": 0, "y": 0 } ] }', ...
    '  ]', ...
    '}' });
  rbad = ngen.doctor(badlib);
  assert_isfalse(rbad.ok);
  assert_istrue(any(contains(rbad.errors, 'format')));
  assert_istrue(any(contains(rbad.errors, 'phases')));

  % (7) A block without any port is valid.
  noport = [destParent, '/noport'];
  mkdir(noport);
  filewrite([noport, '/library.json'], { ...
    '{', ...
    '  "id": "noport",', ...
    '  "title": "No port",', ...
    '  "version": "1.0.0",', ...
    '  "format": 1,', ...
    '  "native": "noport",', ...
    '  "blocks": [', ...
    '    { "type": "b1", "label": "B1", "phases": [ "output" ] }', ...
    '  ]', ...
    '}' });
  rn = ngen.doctor(noport);
  assert_istrue(rn.ok);
  assert_istrue(isempty(rn.errors));
  assert_isfalse(any(contains(rn.warnings, 'ports')));

  rmdir(destParent, 's');
catch ex
  if isdir(destParent)
    rmdir(destParent, 's');
  end
  rethrow(ex);
end
%=============================================================================
