%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Tests for ngen.pywrap - wrap a Python callable as a Nelson function through
% python_engine. The GENERATION is engine-free (asserted always); the real
% end-to-end call is gated on a configured pyenv (python_engine present and a
% Python interpreter on disk).
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
% (1) Generation (no Python needed): a self-contained wrapper file is written.
%=============================================================================
work = strrep([tempdir(), 'ngen_pywrap_', createGUID()], '\', '/');
try
  mkdir(work);
  r = ngen.pywrap('math.sqrt', 'Name', 'my_sqrt', 'Dest', work);
  assert_isequal(r.module, 'math');
  assert_isequal(r.function, 'sqrt');
  assert_isequal(r.name, 'my_sqrt');
  assert_isequal(r.file, [work, '/my_sqrt.m']);
  assert_istrue(isfile(r.file));
  assert_isfalse(r.dryRun);
  assert_istrue(iscell(r.summary) && ~isempty(r.summary));

  txt = fileread(r.file);
  assert_istrue(contains(txt, 'function varargout = my_sqrt(varargin)'));
  assert_istrue(contains(txt, 'import math as ngen_mod'));
  assert_istrue(contains(txt, 'ngen_mod.sqrt('));
  assert_istrue(contains(txt, 'pyrun(code, "ngen_ret"'));
  % Self-contained at run time: the wrapper checks pyenv itself and calls no ngen
  % verb or private helper (only the banner comment names ngen.pywrap).
  assert_istrue(contains(txt, 'pyenv()'));
  assert_isfalse(contains(txt, 'ngen_python_status'));
  assert_isfalse(contains(txt, 'ngen.provision'));

  rmdir(work, 's');
catch ex
  if isdir(work), try, rmdir(work, 's'); catch, end, end
  rethrow(ex);
end
%=============================================================================
% (2) Default NAME derives from the function segment; dotted modules are kept.
%=============================================================================
work2 = strrep([tempdir(), 'ngen_pywrap2_', createGUID()], '\', '/');
try
  mkdir(work2);
  r = ngen.pywrap('numpy.linalg.norm', 'Dest', work2);
  assert_isequal(r.module, 'numpy.linalg');
  assert_isequal(r.function, 'norm');
  assert_isequal(r.name, 'norm');
  assert_istrue(isfile([work2, '/norm.m']));

  % DryRun writes nothing.
  r2 = ngen.pywrap('math.cos', 'Name', 'my_cos', 'Dest', work2, 'DryRun', true);
  assert_istrue(r2.dryRun);
  assert_isfalse(isfile([work2, '/my_cos.m']));

  rmdir(work2, 's');
catch ex
  if isdir(work2), try, rmdir(work2, 's'); catch, end, end
  rethrow(ex);
end
%=============================================================================
% (3) Nargin option emits an exact narginchk.
%=============================================================================
work3 = strrep([tempdir(), 'ngen_pywrap3_', createGUID()], '\', '/');
try
  mkdir(work3);
  ngen.pywrap('math.pow', 'Name', 'my_pow', 'Dest', work3, 'Nargin', 2);
  txt = fileread([work3, '/my_pow.m']);
  assert_istrue(contains(txt, 'narginchk(2, 2)'));
  rmdir(work3, 's');
catch ex
  if isdir(work3), try, rmdir(work3, 's'); catch, end, end
  rethrow(ex);
end
%=============================================================================
% (4) Error identifiers for bad input.
%=============================================================================
work4 = strrep([tempdir(), 'ngen_pywrap4_', createGUID()], '\', '/');
try
  mkdir(work4);
  % Empty target.
  assert_istrue(startsWith(ngen_pywrap_error_id('ngen.pywrap('''')'), 'ngen:invalidTarget'));
  % No dot -> not module.function.
  assert_istrue(startsWith(ngen_pywrap_error_id('ngen.pywrap(''sqrt'')'), 'ngen:invalidTarget'));
  % Invalid identifier in the target.
  assert_istrue(startsWith(ngen_pywrap_error_id('ngen.pywrap(''1bad.func'')'), 'ngen:invalidTarget'));
  % Non-existent Dest.
  assert_istrue(startsWith(ngen_pywrap_error_id('ngen.pywrap(''math.sqrt'', ''Dest'', ''%NOPE%'')'), 'ngen:existingDirectoryExpected'));
  % Overwrite without Force.
  ngen.pywrap('math.sqrt', 'Name', 'dup', 'Dest', work4);
  cmd = ['ngen.pywrap(''math.sqrt'', ''Name'', ''dup'', ''Dest'', ''', work4, ''')'];
  assert_istrue(startsWith(ngen_pywrap_error_id(cmd), 'ngen:targetAlreadyExists'));
  % Force succeeds.
  rF = ngen.pywrap('math.sqrt', 'Name', 'dup', 'Dest', work4, 'Force', true);
  assert_istrue(isfile(rF.file));
  rmdir(work4, 's');
catch ex
  if isdir(work4), try, rmdir(work4, 's'); catch, end, end
  rethrow(ex);
end
%=============================================================================
% (5) GATED end-to-end: a real Python round-trip (scalar / char / vector).
%     Runs only when python_engine is present and a Python is configured.
%=============================================================================
pyReady = false;
if exist('pyenv') ~= 0
  try
    pe = pyenv();
    exe = char(pe.Executable);
    pyReady = ~isempty(exe) && isfile(exe);
  catch
    pyReady = false;
  end
end
if pyReady
  work5 = strrep([tempdir(), 'ngen_pywrap5_', createGUID()], '\', '/');
  try
    mkdir(work5);
    % A trivial local Python module on sys.path.
    filewrite([work5, '/ngen_pw_smoke.py'], { ...
      'def inc(x):', ...
      '    return x + 1', ...
      'def shout(s):', ...
      '    return s.upper()', ...
      'def scale(vec, f):', ...
      '    return [v * f for v in vec]'});
    pyrun("import sys");
    pyrun("sys.path.insert(0, p)", 'p', work5);

    ngen.pywrap('ngen_pw_smoke.inc', 'Name', 'pw_inc', 'Dest', work5);
    ngen.pywrap('ngen_pw_smoke.shout', 'Name', 'pw_shout', 'Dest', work5);
    ngen.pywrap('ngen_pw_smoke.scale', 'Name', 'pw_scale', 'Dest', work5);
    addpath(work5);

    assert_isequal(pw_inc(41), 42);                       % scalar in/out
    assert_isequal(pw_shout('hello'), 'HELLO');           % char in/out
    assert_isequal(double(pw_scale([1 2 3], 10)), [10 20 30]);  % vector in/out

    rmpath(work5);
    rmdir(work5, 's');
  catch ex
    if isdir(work5), try, rmpath(work5); catch, end, try, rmdir(work5, 's'); catch, end, end
    rethrow(ex);
  end
else
  disp('python_engine is not configured (no pyenv); the end-to-end pywrap round-trip is skipped.');
end
%=============================================================================
% Evaluate EXPR and return the identifier of the error it raises, or ''.
function id = ngen_pywrap_error_id(expr)
  id = '';
  try
    eval(expr);
  catch ex
    id = ex.identifier;
  end
end
%=============================================================================
