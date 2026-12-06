%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen.fromheader accepts a 'Directives' set (the SWIG '.i' analog) - a struct or
% JSON file with rename / ignore / mode / dimensions / typemap / calling /
% namespace / module blocks - that turns a TODO-heavy DRAFT into 0-TODO
% descriptors reproducibly. A directive referencing an unknown function or
% parameter is a report WARNING, not a hard error.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
hdr = [tempdir(), 'ngen_dir_', createGUID(), '.h'];
try
  src = { ...
    'void mathutils_scale(const double* x, int n, double* y);', ...
    'double raw_add(double a, double b);', ...
    'long widen(long v);', ...
    'void internal_helper(int z);' };
  filewrite(hdr, src);

  % --- Baseline DRAFT: mathutils_scale is TODO-heavy, widen has a width TODO. -
  [D0, R0] = ngen.fromheader(hdr, 'Module', 'dir');
  assert_isequal(numel(D0), 4);
  assert_istrue(dir_fun(D0, 'mathutils_scale').TODO_COUNT >= 3);
  assert_istrue(dir_fun(D0, 'widen').TODO_COUNT >= 1);

  % --- One declarative directives set resolves every ambiguity. --------------
  dv = struct();
  dv.namespace = 'Directed';
  dv.rename = struct('mathutils_scale', 'mscale');
  dv.ignore = {'internal_helper'};
  dv.mode = struct('mathutils_scale', struct('y', 'output', 'n', 'input'));
  dv.dimensions = struct('mathutils_scale', ...
    struct('x', struct('m', 1, 'n', 'n'), 'y', struct('m', 1, 'n', 'n')));
  dv.typemap = struct('long', 'int64');           % clears widen's width TODO
  dv.calling = struct('raw_add', 'byref');

  [D, R] = ngen.fromheader(hdr, 'Module', 'dir', 'Directives', dv);

  % internal_helper is ignored -> 3 descriptors.
  assert_isequal(numel(D), 3);
  assert_istrue(dir_missing(D, 'internal_helper'));

  % Every descriptor is CLEAN (0 TODO): the directed header binds with no TODO.
  for k = 1:numel(D)
    assert_isequal(D(k).TODO_COUNT, 0);
  end

  % rename: NELSON_NAME renamed, SYMBOL keeps the C name; namespace override.
  f = dir_fun(D, 'mscale');
  assert_isequal(f.SYMBOL, 'mathutils_scale');
  assert_isequal(f.NELSON_NAMESPACE, 'Directed');

  % mode + dimensions resolved the in/out and the shape declaratively.
  v = dir_var(f, 'y');
  assert_isequal(v.MODE, 'output');
  assert_isequal(v.DIMENSION_M, 1);
  assert_isequal(v.DIMENSION_N, 'n');
  assert_istrue(isempty(v.TODO));
  v = dir_var(f, 'x');
  assert_isequal(v.MODE, 'input');
  assert_isequal(v.DIMENSION_N, 'n');
  v = dir_var(f, 'n');
  assert_isequal(v.MODE, 'input');
  assert_istrue(isempty(v.TODO));

  % typemap block: long -> int64 (no width TODO left on widen).
  f = dir_fun(D, 'widen');
  assert_isequal(dir_var(f, 'v').TYPE, 'int64');
  assert_isequal(dir_var(f, 'widen_result').TYPE, 'int64');

  % calling override.
  assert_isequal(dir_fun(D, 'raw_add').CALLING, 'byref');

  % report notes the resolution: some TODOs resolved, none remain.
  assert_istrue(R.directives.resolvedTodoCount > 0);
  assert_isequal(R.directives.remainingTodoCount, 0);
  assert_isequal(R.directives.modeOverrides, 2);
  assert_isequal(R.directives.dimensionOverrides, 2);
  assert_isequal(R.directives.callingOverrides, 1);

  % --- Same directives via a JSON file. --------------------------------------
  jsonPath = [tempdir(), 'ngen_dir_', createGUID(), '.json'];
  filewrite(jsonPath, jsonencode(dv));
  Dj = ngen.fromheader(hdr, 'Module', 'dir', 'Directives', jsonPath);
  assert_isequal(numel(Dj), 3);
  assert_isequal(dir_fun(Dj, 'mscale').TODO_COUNT, 0);
  delete(jsonPath);

  % --- An unknown-symbol directive is a WARNING, not an error. ---------------
  dbad = struct();
  dbad.mode = struct('no_such_fun', struct('p', 'output'));
  dbad.dimensions = struct('mathutils_scale', struct('no_such_param', struct('m', 1, 'n', 'n')));
  [~, Rbad] = ngen.fromheader(hdr, 'Module', 'dir', 'Directives', dbad);
  assert_istrue(dir_warn_has(Rbad.warnings, 'unknown C function ''no_such_fun'''));
  assert_istrue(dir_warn_has(Rbad.warnings, 'unknown parameter ''no_such_param'''));

  % --- An invalid MODE value IS a hard error (a mis-typed directive). ---------
  msg = '';
  try
    ngen.fromheader(hdr, 'Module', 'dir', 'Directives', ...
      struct('mode', struct('raw_add', struct('a', 'sideways'))));
  catch ex
    msg = ex.identifier;
  end
  assert_istrue(startsWith(msg, 'ngen:invalidDirective'));

  delete(hdr);
catch ex
  if isfile(hdr)
    delete(hdr);
  end
  rethrow(ex);
end
%=============================================================================
function f = dir_fun(D, name)
  f = [];
  for k = 1:numel(D)
    if strcmp(D(k).NELSON_NAME, name)
      f = D(k);
      return
    end
  end
  error(['function not found: ', name]);
end
%=============================================================================
function tf = dir_missing(D, name)
  tf = true;
  for k = 1:numel(D)
    if strcmp(D(k).SYMBOL, name)
      tf = false;
      return
    end
  end
end
%=============================================================================
function v = dir_var(f, name)
  v = [];
  for k = 1:numel(f.VARIABLES)
    if strcmp(f.VARIABLES(k).NAME, name)
      v = f.VARIABLES(k);
      return
    end
  end
  error(['variable not found: ', name]);
end
%=============================================================================
function tf = dir_warn_has(warnings, needle)
  tf = false;
  for k = 1:numel(warnings)
    if ~isempty(strfind(warnings{k}, needle))
      tf = true;
      return
    end
  end
end
%=============================================================================
