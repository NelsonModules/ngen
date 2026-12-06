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
destParent = strrep([tempdir(), 'test_ngen_status_', createGUID()], '\', '/');
try
  mkdir(destParent);

  % (1) A macro module has no generated artifacts to track.
  mm = strrep(ngen.module('statmac', destParent), '\', '/');
  rmac = ngen.status(mm);
  assert_istrue(isstruct(rmac));
  assert_isequal(rmac.kind, 'macro');
  assert_istrue(rmac.ok);
  assert_isequal(numel(rmac.items), 0);

  % (2) A freshly generated builtin module: every artifact is up-to-date.
  b = strrep(ngen.module('statbi', destParent, 'Kind', 'builtin'), '\', '/');
  F = struct();
  F.NELSON_NAME = 'statbi_add'; F.NELSON_NAMESPACE = 'Statbi'; F.MODULE_NAME = 'statbi';
  F.SYMBOL = 'c_add'; F.LANGUAGE = 'c'; F.VARIABLES = struct([]);
  F.VARIABLES(1).NAME = 'A'; F.VARIABLES(1).TYPE = 'integer'; F.VARIABLES(1).MODE = 'input';
  F.VARIABLES(2).NAME = 'R'; F.VARIABLES(2).TYPE = 'integer'; F.VARIABLES(2).MODE = 'output';
  ngen.gateway(F, b);

  r0 = ngen.status(b);
  assert_isequal(r0.kind, 'builtin');
  assert_istrue(r0.ok);
  assert_istrue(numel(r0.items) >= 1);
  gatewaySeen = false;
  for k = 1:numel(r0.items)
    assert_isequal(r0.items(k).state, 'up-to-date');
    if ~isempty(strfind(r0.items(k).name, 'Gateway.cpp'))
      gatewaySeen = true;
    end
  end
  assert_istrue(gatewaySeen);

  % (3) Touching a source (a builtin header) marks the generated artifact stale.
  sleep(1.3);
  hdr = [b, '/builtin/include/statbi_addBuiltin.hpp'];
  txt = fileread(hdr);
  filewrite(hdr, [txt, char(10), '// touched by test']);

  r1 = ngen.status(b);
  assert_isfalse(r1.ok);
  gatewayStale = false;
  for k = 1:numel(r1.items)
    if ~isempty(strfind(r1.items(k).name, 'Gateway.cpp'))
      assert_isequal(r1.items(k).state, 'stale');
      gatewayStale = true;
    end
  end
  assert_istrue(gatewayStale);

  % (4) A missing generated artifact is reported as 'missing'.
  gatewayPath = [b, '/builtin/cpp/Gateway.cpp'];
  rmfile(gatewayPath);
  r2 = ngen.status(b);
  assert_isfalse(r2.ok);
  gatewayMissing = false;
  for k = 1:numel(r2.items)
    if ~isempty(strfind(r2.items(k).name, 'Gateway.cpp'))
      assert_isequal(r2.items(k).state, 'missing');
      gatewayMissing = true;
    end
  end
  assert_istrue(gatewayMissing);

  % (5) No-output form prints a tidy table and does not error.
  b2 = strrep(ngen.module('statbi2', destParent, 'Kind', 'builtin'), '\', '/');
  ngen.gateway(F, b2);
  out = evalc('ngen.status(b2);');
  assert_istrue(contains(out, 'ngen.status'));
  assert_istrue(contains(out, 'up-to-date'));

  rmdir(destParent, 's');
catch ex
  if isdir(destParent)
    rmdir(destParent, 's');
  end
  rethrow(ex);
end
%=============================================================================
