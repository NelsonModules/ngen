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
destParent = strrep([tempdir(), 'test_ngen_diff_', createGUID()], '\', '/');
try
  mkdir(destParent);

  % (1) A macro module has no generated gateway artifacts: an empty diff.
  mm = strrep(ngen.module('diffmac', destParent), '\', '/');
  rmac = ngen.diff(mm);
  assert_istrue(isstruct(rmac));
  assert_istrue(rmac.clean);
  assert_isequal(numel(rmac.changed), 0);

  % (2) A freshly generated builtin module: no change -> empty diff.
  b = strrep(ngen.module('diffbi', destParent, 'Kind', 'builtin'), '\', '/');
  F = struct();
  F.NELSON_NAME = 'diffbi_add'; F.NELSON_NAMESPACE = 'Diffbi'; F.MODULE_NAME = 'diffbi';
  F.SYMBOL = 'c_add'; F.LANGUAGE = 'c'; F.VARIABLES = struct([]);
  F.VARIABLES(1).NAME = 'A'; F.VARIABLES(1).TYPE = 'integer'; F.VARIABLES(1).MODE = 'input';
  F.VARIABLES(2).NAME = 'R'; F.VARIABLES(2).TYPE = 'integer'; F.VARIABLES(2).MODE = 'output';
  ngen.gateway(F, b);

  r0 = ngen.diff(b);
  assert_istrue(r0.clean);
  assert_isequal(numel(r0.changed), 0);

  % (3) Alter a source: add a new <name>Builtin.hpp header the gateway does not
  %     yet register. The regeneration preview must report Gateway.cpp changed.
  newHpp = [b, '/builtin/include/diffbi_mulBuiltin.hpp'];
  filewrite(newHpp, { ...
    '#pragma once', ...
    '#include "ArrayOf.hpp"', ...
    'namespace Nelson {', ...
    '    namespace DiffbiGateway {', ...
    '        ArrayOfVector diffbi_mulBuiltin(int nLhs, const ArrayOfVector& argIn);', ...
    '    }', ...
    '}' });

  r1 = ngen.diff(b);
  assert_isfalse(r1.clean);
  assert_istrue(numel(r1.changed) >= 1);
  gatewayReported = false;
  for k = 1:numel(r1.files)
    if ~isempty(strfind(r1.files(k).name, 'Gateway.cpp'))
      gatewayReported = true;
      assert_isequal(r1.files(k).status, 'modified');
      assert_istrue(~isempty(strfind(r1.files(k).diff, 'diffbi_mul')));
    end
  end
  assert_istrue(gatewayReported);

  % (4) No-output form prints a readable summary and does not error.
  txt = evalc('ngen.diff(b);');
  assert_istrue(contains(txt, 'ngen.diff'));
  assert_istrue(contains(txt, 'Gateway.cpp'));

  rmdir(destParent, 's');
catch ex
  if isdir(destParent)
    rmdir(destParent, 's');
  end
  rethrow(ex);
end
%=============================================================================
