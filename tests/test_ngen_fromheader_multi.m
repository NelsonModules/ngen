%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen.fromheader accepts a cellstr of header files or a directory (every *.h),
% concatenating the descriptors of all headers. A typedef declared in one header
% and used in another resolves across the set.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
root = [tempdir(), 'ngen_multi_', createGUID()];
try
  mkdir(root);
  hA = [root, '/a.h'];
  hB = [root, '/b.h'];
  filewrite(hA, { ...
    'typedef double real_t;', ...
    'real_t a_add(real_t a, real_t b);' });
  filewrite(hB, { ...
    'real_t b_scale(real_t v, real_t f);', ...   % real_t declared in a.h
    'int b_count(void);' });

  % --- cellstr of two files: 3 functions total; cross-file typedef resolves. -
  [D, report] = ngen.fromheader({hA, hB}, 'Module', 'multi');
  assert_isequal(report.descriptorCount, 3);
  assert_istrue(ngen_multi_has(D, 'a_add'));
  assert_istrue(ngen_multi_has(D, 'b_scale'));
  assert_istrue(ngen_multi_has(D, 'b_count'));
  f = ngen_multi_fun(D, 'b_scale');
  v = ngen_multi_var(f, 'v');
  assert_isequal(v.TYPE, 'double');    % real_t (from a.h) resolved in b.h

  % --- directory input: every *.h parsed, same 3 functions. -----------------
  [D2, report2] = ngen.fromheader(root, 'Module', 'multi');
  assert_isequal(report2.descriptorCount, 3);

  % --- a missing single file still raises the stable identifier. -------------
  msg = '';
  try
    ngen.fromheader([root, '/no_such_', createGUID(), '.h']);
  catch ex
    msg = ex.identifier;
  end
  assert_istrue(startsWith(msg, 'ngen:existingFileExpected'));

  rmdir(root, 's');
catch ex
  if isdir(root)
    try, rmdir(root, 's'); catch, end
  end
  rethrow(ex);
end
%=============================================================================
function tf = ngen_multi_has(D, nelsonName)
  tf = false;
  for k = 1:numel(D)
    if strcmp(D(k).NELSON_NAME, nelsonName)
      tf = true;
      return
    end
  end
end
%=============================================================================
function f = ngen_multi_fun(D, nelsonName)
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
function v = ngen_multi_var(f, varName)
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
