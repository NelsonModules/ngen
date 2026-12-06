%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen.fromheader links an array parameter to an adjacent size/dimension scalar
% (a DRAFT DIMENSION_N = the size parameter name, DIMENSION_M = 1) and fills a
% fixed array extent from a [N] declarator or an object-like #define constant.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
hdr = [tempdir(), 'ngen_dim_', createGUID(), '.h'];
try
  src = { ...
    '#define NCOEF 8', ...
    'void dim_after(const double* x, int n);', ...      % size AFTER the array
    'void dim_before(int len, double* y);', ...          % size BEFORE the array
    'void dim_fixed(double buf[NCOEF]);', ...            % fixed via #define
    'void dim_literal(float g[3]);', ...                 % fixed via literal
    'void dim_none(const double* z);' };                 % no detectable size
  filewrite(hdr, src);

  D = ngen.fromheader(hdr, 'Module', 'dim');

  % --- size AFTER: x links to n. --------------------------------------------
  f = ngen_dim_fun(D, 'dim_after');
  v = ngen_dim_var(f, 'x');
  assert_isequal(v.DIMENSION_M, 1);
  assert_isequal(v.DIMENSION_N, 'n');
  assert_istrue(~isempty(v.TODO));               % still flagged to confirm

  % --- size BEFORE: y links to len. -----------------------------------------
  f = ngen_dim_fun(D, 'dim_before');
  v = ngen_dim_var(f, 'y');
  assert_isequal(v.DIMENSION_M, 1);
  assert_isequal(v.DIMENSION_N, 'len');

  % --- fixed via #define NCOEF 8. -------------------------------------------
  f = ngen_dim_fun(D, 'dim_fixed');
  v = ngen_dim_var(f, 'buf');
  assert_isequal(v.DIMENSION_M, 1);
  assert_isequal(v.DIMENSION_N, '8');

  % --- fixed via a literal extent. ------------------------------------------
  f = ngen_dim_fun(D, 'dim_literal');
  v = ngen_dim_var(f, 'g');
  assert_isequal(v.DIMENSION_N, '3');

  % --- fully ambiguous: DIMENSION stays empty (+ TODO). ---------------------
  f = ngen_dim_fun(D, 'dim_none');
  v = ngen_dim_var(f, 'z');
  assert_istrue(isempty(v.DIMENSION_N));
  assert_istrue(~isempty(v.TODO));

  delete(hdr);
catch ex
  if isfile(hdr)
    delete(hdr);
  end
  rethrow(ex);
end
%=============================================================================
function f = ngen_dim_fun(D, nelsonName)
  f = [];
  for k = 1:numel(D)
    if strcmp(D(k).NELSON_NAME, nelsonName)
      f = D(k);
      return
    end
  end
  error(['function not found: ', nelsonName]);
end
%=============================================================================
function v = ngen_dim_var(f, varName)
  v = [];
  for k = 1:numel(f.VARIABLES)
    if strcmp(f.VARIABLES(k).NAME, varName)
      v = f.VARIABLES(k);
      return
    end
  end
  error(['variable not found: ', varName]);
end
%=============================================================================
