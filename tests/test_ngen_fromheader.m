%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen.fromheader generates a DRAFT FUNCTIONS descriptor array from a C header
% with the lightweight pure-.m prototype parser. Assert the C -> TYPE mapping,
% the MODE inference, the TODO channel, and that non-goal prototypes are stubbed
% (never dropped silently).
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
hdr = [tempdir(), 'test_ngen_hdr_', createGUID(), '.h'];
try
  src = { ...
    '/* sample C header for ngen.fromheader */', ...
    '#ifdef __cplusplus', ...
    'extern "C" {', ...
    '#endif', ...
    '#include <stdint.h>', ...
    '#define UNUSED_MACRO 42', ...
    'double add(double a, double b);', ...
    'void scale(const double* x, int n, double* y); // in-place-ish', ...
    'int64_t counter(void);', ...
    'float _Complex cmul(float _Complex z);', ...
    'const char* name(void);', ...
    'unsigned long widen(size_t count);', ...
    'void use_struct(struct Foo f);', ...
    'typedef void (*callback_t)(int code);', ...
    'void reg(int (*cb)(int));', ...
    'int', ...
    '  multi_line(const float* in,', ...
    '             int len);', ...
    '#ifdef __cplusplus', ...
    '}', ...
    '#endif' };
  filewrite(hdr, src);

  [D, report] = ngen.fromheader(hdr, 'Module', 'sample', 'Namespace', 'Sample');

  % --- Seven prototypes parse; three non-goal prototypes are stubbed. --------
  assert_isequal(numel(D), 7);
  assert_isequal(report.descriptorCount, 7);
  assert_isequal(numel(report.stubs), 3);

  % Every descriptor carries the common shape and a DRAFT banner.
  for k = 1:numel(D)
    assert_isequal(D(k).MODULE_NAME, 'sample');
    assert_isequal(D(k).NELSON_NAMESPACE, 'Sample');
    assert_isequal(D(k).LANGUAGE, 'c');
    % A C header is an ordinary by-value ABI: fromheader defaults C to 'byval'.
    assert_isequal(D(k).CALLING, 'byval');
    assert_istrue(iscell(D(k).TODO));
    assert_istrue(~isempty(D(k).TODO));
  end

  % --- add: two by-value double inputs + a double output from the return. ----
  f = ngen_find_fun(D, 'add');
  assert_isequal(f.SYMBOL, 'add');
  assert_isequal(numel(f.VARIABLES), 3);
  v = ngen_find_var(f, 'a');   assert_isequal(v.TYPE, 'double'); assert_isequal(v.MODE, 'input');
  v = ngen_find_var(f, 'b');   assert_isequal(v.TYPE, 'double'); assert_isequal(v.MODE, 'input');
  v = ngen_find_var(f, 'add_result'); assert_isequal(v.TYPE, 'double'); assert_isequal(v.MODE, 'output');

  % --- scale: const double* input, int n input (+TODO), double* in_out (+TODO).
  f = ngen_find_fun(D, 'scale');
  v = ngen_find_var(f, 'x'); assert_isequal(v.TYPE, 'double_array'); assert_isequal(v.MODE, 'input');
  assert_istrue(~isempty(v.TODO));  % dimension TODO
  v = ngen_find_var(f, 'n'); assert_isequal(v.TYPE, 'int32'); assert_isequal(v.MODE, 'input');
  assert_istrue(~isempty(v.TODO));  % size-driver TODO
  v = ngen_find_var(f, 'y'); assert_isequal(v.TYPE, 'double_array'); assert_isequal(v.MODE, 'in_out');
  assert_istrue(~isempty(v.TODO));  % confirm in/out TODO

  % --- counter: void params -> no args; int64 output from the return. --------
  f = ngen_find_fun(D, 'counter');
  assert_isequal(numel(f.VARIABLES), 1);
  v = ngen_find_var(f, 'counter_result'); assert_isequal(v.TYPE, 'int64'); assert_isequal(v.MODE, 'output');

  % --- cmul: float _Complex -> scomplex, in and out. -------------------------
  f = ngen_find_fun(D, 'cmul');
  v = ngen_find_var(f, 'z'); assert_isequal(v.TYPE, 'scomplex'); assert_isequal(v.MODE, 'input');
  v = ngen_find_var(f, 'cmul_result'); assert_isequal(v.TYPE, 'scomplex'); assert_isequal(v.MODE, 'output');

  % --- name: const char* return -> character output (+TODO). -----------------
  f = ngen_find_fun(D, 'name');
  v = ngen_find_var(f, 'name_result'); assert_isequal(v.TYPE, 'character'); assert_isequal(v.MODE, 'output');
  assert_istrue(~isempty(v.TODO));

  % --- widen: size_t -> uint64 (+TODO); unsigned long -> uint32 (+TODO). -----
  f = ngen_find_fun(D, 'widen');
  v = ngen_find_var(f, 'count'); assert_isequal(v.TYPE, 'uint64'); assert_istrue(~isempty(v.TODO));
  v = ngen_find_var(f, 'widen_result'); assert_isequal(v.TYPE, 'uint32'); assert_istrue(~isempty(v.TODO));

  % --- multi_line: joined multi-line prototype; ALL-CAPS-free int return. -----
  f = ngen_find_fun(D, 'multi_line');
  v = ngen_find_var(f, 'in'); assert_isequal(v.TYPE, 'single_array'); assert_isequal(v.MODE, 'input');
  v = ngen_find_var(f, 'len'); assert_isequal(v.TYPE, 'int32'); assert_isequal(v.MODE, 'input');
  v = ngen_find_var(f, 'multi_line_result'); assert_isequal(v.TYPE, 'int32'); assert_isequal(v.MODE, 'output');

  % --- Non-goal prototypes are stubbed, not dropped. -------------------------
  assert_istrue(ngen_has_stub(report.stubs, 'use_struct'));
  assert_istrue(ngen_has_stub(report.stubs, 'callback_t'));
  assert_istrue(ngen_has_stub(report.stubs, 'reg'));

  % --- Output option writes both the .json and the companion .todo.md. -------
  outJson = [tempdir(), 'test_ngen_hdr_out_', createGUID(), '.json'];
  D2 = ngen.fromheader(hdr, 'Output', outJson);
  assert_istrue(isfile(outJson));
  [od, ob, ~] = fileparts(outJson);
  todoMd = [od, '/', ob, '.todo.md'];
  assert_istrue(isfile(todoMd));
  md = fileread(todoMd);
  assert_istrue(~isempty(strfind(md, 'DRAFT')));
  assert_istrue(~isempty(strfind(md, 'Stubbed')));
  % Default Module derives from the header basename (sanitized identifier).
  assert_istrue(~isempty(regexp(D2(1).MODULE_NAME, '^[A-Za-z_][A-Za-z0-9_]*$', 'once')));
  delete(outJson);
  delete(todoMd);

  % --- A missing file raises the public identifier. --------------------------
  msg = '';
  try
    ngen.fromheader([tempdir(), 'no_such_header_', createGUID(), '.h']);
  catch ex
    msg = ex.identifier;
  end
  assert_istrue(startsWith(msg, 'ngen:existingFileExpected'));

  delete(hdr);
catch ex
  if isfile(hdr)
    delete(hdr);
  end
  rethrow(ex);
end
%=============================================================================
function f = ngen_find_fun(D, nelsonName)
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
function v = ngen_find_var(f, varName)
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
function tf = ngen_has_stub(stubs, needle)
  tf = false;
  for k = 1:numel(stubs)
    if ~isempty(strfind(stubs(k).SIGNATURE, needle))
      tf = true;
      return
    end
  end
end
%=============================================================================
