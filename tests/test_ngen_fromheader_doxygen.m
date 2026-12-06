%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen.fromheader is Doxygen-aware: a doc-comment preceding a prototype sets the
% VARIABLE MODE CONFIDENTLY from @param[in]/@param[out]/@param[in,out] (no TODO,
% overriding the pointer heuristic) and captures @brief / @param / @return
% descriptions, which ngen.gateway 'EmitHelp' then uses in the help page.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
hdr = [tempdir(), 'ngen_dox_', createGUID(), '.h'];
try
  src = { ...
    '/**', ...
    ' * @brief Add two integers and return the sum.', ...
    ' * @param[in] a the first addend', ...
    ' * @param[in] b the second addend', ...
    ' * @return the sum a + b', ...
    ' */', ...
    'int dox_add(int a, int b);', ...
    '', ...
    '/*!', ...
    ' * @brief Scale a buffer in place by a factor.', ...
    ' * @param[in,out] x the buffer, overwritten with the scaled values', ...
    ' * @param[in] n the element count', ...
    ' * @param[in] factor the scale factor', ...
    ' */', ...
    'void dox_scale(double* x, int n, double factor);', ...
    '', ...
    '/// Fill a destination buffer from a source buffer.', ...
    '/// @param[out] dst the destination', ...
    '/// @param[in] src the source', ...
    '/// @param[in] n the count', ...
    'void dox_copy(double* dst, const double* src, int n);' };
  filewrite(hdr, src);

  [D, report] = ngen.fromheader(hdr, 'Module', 'dox', 'Namespace', 'Dox');
  assert_isequal(report.descriptorCount, 3);
  assert_isequal(report.functionCount, 3);

  % --- dox_add: fully documented by-value scalars -> CLEAN (0 TODO). --------
  f = ngen_dox_fun(D, 'dox_add');
  assert_isequal(f.TODO_COUNT, 0);
  assert_istrue(isempty(f.TODO));                 % no DRAFT banner when clean
  assert_isequal(f.DESCRIPTION, 'Add two integers and return the sum.');
  assert_isequal(f.RETURN_DESCRIPTION, 'the sum a + b');
  v = ngen_dox_var(f, 'a');
  assert_isequal(v.MODE, 'input'); assert_istrue(isempty(v.TODO));
  assert_isequal(v.DESCRIPTION, 'the first addend');
  v = ngen_dox_var(f, 'b');
  assert_isequal(v.DESCRIPTION, 'the second addend');
  v = ngen_dox_var(f, 'dox_add_result');
  assert_isequal(v.MODE, 'output');
  assert_isequal(v.DESCRIPTION, 'the sum a + b');

  % --- dox_scale: @param[in,out] sets MODE confidently (no mode TODO). ------
  f = ngen_dox_fun(D, 'dox_scale');
  v = ngen_dox_var(f, 'x');
  assert_isequal(v.MODE, 'in_out');
  assert_isequal(v.DESCRIPTION, 'the buffer, overwritten with the scaled values');
  % The only TODO left on x is about DIMENSION, never about MODE.
  for t = 1:numel(v.TODO)
    assert_isfalse(~isempty(strfind(v.TODO{t}, 'confirm input / output / in_out')));
  end
  v = ngen_dox_var(f, 'factor');
  assert_isequal(v.MODE, 'input');
  assert_isequal(v.DESCRIPTION, 'the scale factor');

  % --- dox_copy: /// line doc-run; @param[out] overrides the const heuristic.
  f = ngen_dox_fun(D, 'dox_copy');
  v = ngen_dox_var(f, 'dst');
  assert_isequal(v.MODE, 'output');               % [out] overrides in_out default
  v = ngen_dox_var(f, 'src');
  assert_isequal(v.MODE, 'input');
  assert_isequal(v.DESCRIPTION, 'the source');

  delete(hdr);
catch ex
  if isfile(hdr)
    delete(hdr);
  end
  rethrow(ex);
end
%=============================================================================
% EmitHelp uses the captured descriptions in the generated per-builtin help.
NAME = 'doxmod';
parent = [tempdir(), 'ngen_doxemit_', createGUID()];
hdr2 = [tempdir(), 'ngen_dox2_', createGUID(), '.h'];
try
  src2 = { ...
    '/**', ...
    ' * @brief Compute the hypotenuse of a right triangle.', ...
    ' * @param[in] a one leg length', ...
    ' * @param[in] b the other leg length', ...
    ' * @return the hypotenuse sqrt(a*a + b*b)', ...
    ' */', ...
    'double doxmod_hypot(double a, double b);' };
  filewrite(hdr2, src2);
  D2 = ngen.fromheader(hdr2, 'Module', NAME, 'Namespace', 'Doxmod');
  mkdir(parent);
  created = ngen.module(NAME, parent, 'Kind', 'builtin');
  ngen.gateway(D2, created, 'EmitHelp', true);
  xmlPath = [created, '/help/en_US/xml/', NAME, '_hypot.xml'];
  assert_istrue(isfile(xmlPath));
  xml = fileread(xmlPath);
  assert_istrue(~isempty(strfind(xml, 'Compute the hypotenuse of a right triangle.')));
  assert_istrue(~isempty(strfind(xml, 'one leg length')));
  assert_istrue(~isempty(strfind(xml, 'the other leg length')));
  assert_istrue(~isempty(strfind(xml, 'the hypotenuse')));
  % No leftover placeholders.
  assert_isfalse(~isempty(strfind(xml, '@NGEN_NAME@')));
  assert_isfalse(~isempty(strfind(xml, 'TODO: describe')));

  rmdir(parent, 's');
  delete(hdr2);
catch ex
  if isdir(parent)
    try, rmdir(parent, 's'); catch, end
  end
  if isfile(hdr2)
    try, delete(hdr2); catch, end
  end
  rethrow(ex);
end
%=============================================================================
function f = ngen_dox_fun(D, nelsonName)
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
function v = ngen_dox_var(f, varName)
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
