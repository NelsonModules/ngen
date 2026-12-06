%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Tests for ngen.juliawrap - wrap a Julia callable as a Nelson function through
% julia_engine. The GENERATION is engine-free (asserted always); the real
% end-to-end call is gated on a configured jlenv (julia_engine present and a
% Julia interpreter on disk).
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
% (1) Generation (no Julia needed): a self-contained wrapper file is written.
%=============================================================================
work = strrep([tempdir(), 'ngen_jw_', createGUID()], '\', '/');
try
  mkdir(work);
  r = ngen.juliawrap('Base.sqrt', 'Name', 'my_jsqrt', 'Dest', work);
  assert_isequal(r.module, 'Base');
  assert_isequal(r.function, 'sqrt');
  assert_isequal(r.name, 'my_jsqrt');
  assert_isequal(r.file, [work, '/my_jsqrt.m']);
  assert_istrue(isfile(r.file));
  assert_isfalse(r.dryRun);

  txt = fileread(r.file);
  assert_istrue(contains(txt, 'function varargout = my_jsqrt(varargin)'));
  assert_istrue(contains(txt, 'import Base'));
  assert_istrue(contains(txt, 'Base.sqrt('));
  assert_istrue(contains(txt, 'jlrun(code, "ngen_ret"'));
  assert_istrue(contains(txt, 'jlenv()'));
  assert_isfalse(contains(txt, 'ngen_julia_status'));

  rmdir(work, 's');
catch ex
  if isdir(work), try, rmdir(work, 's'); catch, end, end
  rethrow(ex);
end
%=============================================================================
% (2) Default NAME derives from the function segment; dotted modules are kept.
%=============================================================================
work2 = strrep([tempdir(), 'ngen_jw2_', createGUID()], '\', '/');
try
  mkdir(work2);
  r = ngen.juliawrap('LinearAlgebra.norm', 'Dest', work2);
  assert_isequal(r.module, 'LinearAlgebra');
  assert_isequal(r.function, 'norm');
  assert_isequal(r.name, 'norm');
  assert_istrue(isfile([work2, '/norm.m']));

  r2 = ngen.juliawrap('Base.cos', 'Name', 'my_jcos', 'Dest', work2, 'DryRun', true);
  assert_istrue(r2.dryRun);
  assert_isfalse(isfile([work2, '/my_jcos.m']));

  % Nargin option emits an exact narginchk.
  ngen.juliawrap('Base.max', 'Name', 'my_jmax', 'Dest', work2, 'Nargin', 2);
  assert_istrue(contains(fileread([work2, '/my_jmax.m']), 'narginchk(2, 2)'));

  rmdir(work2, 's');
catch ex
  if isdir(work2), try, rmdir(work2, 's'); catch, end, end
  rethrow(ex);
end
%=============================================================================
% (3) Error identifiers for bad input.
%=============================================================================
work3 = strrep([tempdir(), 'ngen_jw3_', createGUID()], '\', '/');
try
  mkdir(work3);
  assert_istrue(startsWith(ngen_juliawrap_error_id('ngen.juliawrap('''')'), 'ngen:invalidTarget'));
  assert_istrue(startsWith(ngen_juliawrap_error_id('ngen.juliawrap(''sqrt'')'), 'ngen:invalidTarget'));
  assert_istrue(startsWith(ngen_juliawrap_error_id('ngen.juliawrap(''1bad.func'')'), 'ngen:invalidTarget'));
  assert_istrue(startsWith(ngen_juliawrap_error_id('ngen.juliawrap(''Base.sqrt'', ''Dest'', ''%NOPE%'')'), 'ngen:existingDirectoryExpected'));
  ngen.juliawrap('Base.sqrt', 'Name', 'dup', 'Dest', work3);
  cmd = ['ngen.juliawrap(''Base.sqrt'', ''Name'', ''dup'', ''Dest'', ''', work3, ''')'];
  assert_istrue(startsWith(ngen_juliawrap_error_id(cmd), 'ngen:targetAlreadyExists'));
  rF = ngen.juliawrap('Base.sqrt', 'Name', 'dup', 'Dest', work3, 'Force', true);
  assert_istrue(isfile(rF.file));
  rmdir(work3, 's');
catch ex
  if isdir(work3), try, rmdir(work3, 's'); catch, end, end
  rethrow(ex);
end
%=============================================================================
% (4) GATED end-to-end: a real Julia round-trip (scalar / char / vector).
%     Runs only when julia_engine is present and a Julia is configured.
%=============================================================================
jlReady = false;
if exist('jlenv') ~= 0
  try
    je = jlenv();
    exe = char(je.Executable);
    jlReady = ~isempty(exe) && isfile(exe);
  catch
    jlReady = false;
  end
end
if jlReady
  work4 = strrep([tempdir(), 'ngen_jw4_', createGUID()], '\', '/');
  try
    mkdir(work4);
    ngen.juliawrap('Base.sqrt', 'Name', 'jw_sqrt', 'Dest', work4);
    ngen.juliawrap('Base.uppercase', 'Name', 'jw_up', 'Dest', work4);
    ngen.juliawrap('Base.reverse', 'Name', 'jw_rev', 'Dest', work4);
    addpath(work4);

    assert_isequal(jw_sqrt(16), 4);                     % scalar in/out
    assert_isequal(jw_up('hello'), 'HELLO');            % char in/out
    assert_isequal(double(jw_rev([1 2 3])), [3 2 1]);   % vector in/out

    rmpath(work4);
    rmdir(work4, 's');
  catch ex
    if isdir(work4), try, rmpath(work4); catch, end, try, rmdir(work4, 's'); catch, end, end
    rethrow(ex);
  end
else
  disp('julia_engine is not configured (no jlenv); the end-to-end juliawrap round-trip is skipped.');
end
%=============================================================================
function id = ngen_juliawrap_error_id(expr)
  id = '';
  try
    eval(expr);
  catch ex
    id = ex.identifier;
  end
end
%=============================================================================
