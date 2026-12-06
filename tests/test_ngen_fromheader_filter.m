%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen.fromheader 'Include' / 'Exclude' (regexp) select which prototypes to bind
% (skipped ones are omitted and counted in report.skipped), and 'StripPrefix'
% drops a leading prefix from NELSON_NAME while SYMBOL keeps the full C name.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
hdr = [tempdir(), 'ngen_flt_', createGUID(), '.h'];
try
  src = { ...
    'double mylib_add(double a, double b);', ...
    'double mylib_sub(double a, double b);', ...
    'int mylib_internal_helper(int a);', ...
    'double other_mul(double a, double b);' };
  filewrite(hdr, src);

  % --- Include: only names matching '^mylib_' bind (3 of 4). ----------------
  [D, report] = ngen.fromheader(hdr, 'Module', 'flt', 'Include', '^mylib_');
  assert_isequal(report.descriptorCount, 3);
  assert_isequal(report.skipped, 1);
  assert_isfalse(ngen_flt_has(D, 'other_mul'));

  % --- Exclude: drop the internal helper. -----------------------------------
  [D, report] = ngen.fromheader(hdr, 'Module', 'flt', 'Exclude', 'internal');
  assert_isequal(report.descriptorCount, 3);
  assert_isequal(report.skipped, 1);
  assert_isfalse(ngen_flt_has(D, 'mylib_internal_helper'));

  % --- Include + Exclude together. ------------------------------------------
  [D, report] = ngen.fromheader(hdr, 'Module', 'flt', 'Include', '^mylib_', 'Exclude', 'internal');
  assert_isequal(report.descriptorCount, 2);
  assert_isequal(report.skipped, 2);

  % --- StripPrefix: NELSON_NAME drops 'mylib_', SYMBOL keeps the full name. --
  D = ngen.fromheader(hdr, 'Module', 'flt', 'Include', '^mylib_add$', 'StripPrefix', 'mylib_');
  assert_isequal(numel(D), 1);
  assert_isequal(D(1).NELSON_NAME, 'add');
  assert_isequal(D(1).SYMBOL, 'mylib_add');

  delete(hdr);
catch ex
  if isfile(hdr)
    delete(hdr);
  end
  rethrow(ex);
end
%=============================================================================
function tf = ngen_flt_has(D, nelsonName)
  tf = false;
  for k = 1:numel(D)
    if strcmp(D(k).NELSON_NAME, nelsonName)
      tf = true;
      return
    end
  end
end
%=============================================================================
