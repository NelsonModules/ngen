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

  % (1) A macro module: kind, metadata, one public function, zero builtins.
  m = strrep(ngen.module('infomac', destParent, 'License', 'MIT', ...
    'Version', '1.2.3', 'Description', 'x'), '\', '/');
  s = ngen.info(m);
  assert_istrue(isstruct(s));
  assert_isequal(s.name, 'infomac');
  assert_isequal(s.kind, 'macro');
  assert_isequal(s.version, '1.2.3');
  assert_isequal(s.license, 'MIT');
  assert_istrue(~isempty(s.nelson));
  assert_istrue(s.functions >= 1);   % at least infomac_version.m
  assert_isequal(s.builtins, 0);
  assert_istrue(islogical(s.ok));
  assert_istrue(s.ok);

  % (2) No-output form prints and does not error.
  txt = evalc('ngen.info(m);');
  assert_istrue(contains(txt, 'infomac'));
  assert_istrue(contains(txt, 'macro'));
  assert_istrue(contains(txt, 'functions'));
  assert_istrue(contains(txt, 'doctor'));

  % (3) A builtin module with one registered builtin.
  b = strrep(ngen.module('infobi', destParent, 'Kind', 'builtin'), '\', '/');
  F = struct();
  F.NELSON_NAME = 'infobi_add'; F.NELSON_NAMESPACE = 'Infobi'; F.MODULE_NAME = 'infobi';
  F.SYMBOL = 'c_add'; F.LANGUAGE = 'c'; F.VARIABLES = struct([]);
  F.VARIABLES(1).NAME = 'A'; F.VARIABLES(1).TYPE = 'integer'; F.VARIABLES(1).MODE = 'input';
  F.VARIABLES(2).NAME = 'R'; F.VARIABLES(2).TYPE = 'integer'; F.VARIABLES(2).MODE = 'output';
  ngen.gateway(F, b);
  sb = ngen.info(b);
  assert_isequal(sb.kind, 'builtin');
  assert_isequal(sb.builtins, 1);

  rmdir(destParent, 's');
catch ex
  if isdir(destParent)
    rmdir(destParent, 's');
  end
  rethrow(ex);
end
%=============================================================================
