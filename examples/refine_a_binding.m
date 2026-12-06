%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Refine an ambiguous C header binding with a typemap and a directives file.
%
% A C header does not encode input/output intent, array sizes, or what a library
% alias means, so ngen.fromheader returns a DRAFT full of TODO markers. Rather
% than hand-edit the generated C++, you resolve the ambiguities DECLARATIVELY in
% a small directives file (the SWIG '.i' analog) and re-run: the same header now
% binds CLEAN. This demo parses examples/fixtures/widgets.h twice - as a raw
% draft, then directed by examples/fixtures/widgets.directives.json.
%=============================================================================
if ~ismodule('ngen')
  run([fileparts(mfilename('fullpathext')), '/../loader.m']);
end
%=============================================================================
disp('=== ngen demo: typemaps and directives (the SWIG .i workflow) ===');

thisdir = fileparts(mfilename('fullpathext'));
header = [thisdir, '/fixtures/widgets.h'];
directives = [thisdir, '/fixtures/widgets.directives.json'];

% --- 1. Raw draft: ambiguous, TODO-heavy, one library alias stubbed. --------
disp(' ');
disp('--- draft (no directives) ---');
[D0, R0] = ngen.fromheader(header, 'Module', 'widgets');
disp(['Descriptors    : ', num2str(R0.descriptorCount)]);
disp(['Clean (0 TODO) : ', num2str(R0.cleanCount)]);
disp(['Needs review   : ', num2str(R0.needsReviewCount)]);
disp(['Stubs          : ', num2str(R0.stubCount)]);
for k = 1:numel(D0)
  disp(['  ', D0(k).SYMBOL, ' : TODO_COUNT = ', num2str(D0(k).TODO_COUNT)]);
end

% --- 2. Directed: the JSON file resolves every ambiguity. -------------------
disp(' ');
disp('--- directed (widgets.directives.json) ---');
[D, R] = ngen.fromheader(header, 'Module', 'widgets', 'Directives', directives);
disp(['Descriptors    : ', num2str(R.descriptorCount), '  (widget_debug_dump ignored)']);
disp(['TODOs resolved : ', num2str(R.directives.resolvedTodoCount)]);
disp(['TODOs remaining: ', num2str(R.directives.remainingTodoCount)]);
for k = 1:numel(D)
  f = D(k);
  disp(['  ', f.SYMBOL, ' -> ', f.NELSON_NAME, '  (TODO_COUNT = ', num2str(f.TODO_COUNT), ')']);
  for j = 1:numel(f.VARIABLES)
    v = f.VARIABLES(j);
    dims = '';
    if ~isempty(v.DIMENSION_N)
      dims = ['  [', num2str(v.DIMENSION_M), ' x ', num2str(v.DIMENSION_N), ']'];
    end
    disp(['      ', v.NAME, ' : ', v.TYPE, ' [', v.MODE, ']', dims]);
  end
end

% The directed descriptors are CLEAN: 0 TODO everywhere, ready for ngen.gateway.
allClean = true;
for k = 1:numel(D)
  if D(k).TODO_COUNT ~= 0
    allClean = false;
  end
end
disp(' ');
if allClean
  disp('All descriptors are CLEAN (0 TODO): the directed header is ready to');
  disp('feed straight to ngen.gateway / ngen.extension - the reproducible');
  disp('SWIG-.i workflow: draft once, write a directives file, re-run clean.');
else
  error('refine_a_binding: expected all descriptors to be clean');
end
disp('=== demo done ===');
%=============================================================================
