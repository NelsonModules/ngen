%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% The flagship one command: ngen.wrap. Point it at a target and it DETECTS what
% the target is (a C header, a C++ class header, an FMU or a directory holding
% one), ROUTES to the right verb, then builds, loads, validates and prints a
% friendly "try it" summary - a whole module from a single call.
%
% This demo is toolchain-free: it uses 'DryRun' (which plans and drafts without
% writing, building or touching the loader) and 'Detect' (which only answers
% "what is this?"). The commented real-build form at the end shows the ONE call
% that turns a C library into a loaded, callable module (needs cmake + a
% compiler; the gated proof is tests/test_ngen_wrap_build.m).
%=============================================================================
if ~ismodule('ngen')
  run([fileparts(mfilename('fullpathext')), '/../loader.m']);
end
%=============================================================================
disp('=== ngen demo: wrap a library in one command ===');

parent = [tempdir(), 'ngen_wrap_demo_', createGUID()];
mkdir(parent);
try
  % A tiny C library header with two clean scalar functions.
  header = [parent, '/mylib.h'];
  filewrite(header, { ...
    'int mylib_add(int a, int b);', ...
    'double mylib_scale(double x, double factor);' });

  % One command, planned with 'DryRun': detect the C route, draft the binding.
  disp('--- ngen.wrap(header, ''DryRun'', true) ---');
  result = ngen.wrap(header, 'Name', 'mylib', 'Dest', parent, 'DryRun', true);
  disp(['kind             : ', result.kind]);
  disp(['bound functions  : ', num2str(numel(result.descriptors))]);
  disp(['planned module   : ', result.module]);
  disp(['try it           : ', result.tryIt]);

  % 'Detect' just answers "what is this?" - here a flat C handle API becomes a
  % C route whose ObjectApi facade is auto-enabled.
  handleHeader = [parent, '/ctx.h'];
  filewrite(handleHeader, { ...
    'typedef struct Ctx Ctx;', ...
    'Ctx* ctx_create(int seed);', ...
    'int ctx_get(Ctx* c);', ...
    'void ctx_set(Ctx* c, int v);', ...
    'void ctx_destroy(Ctx* c);' });
  disp('--- ngen.wrap(handleHeader, ''DryRun'', true) auto-detects the object ---');
  handleResult = ngen.wrap(handleHeader, 'Name', 'ctxmod', 'Dest', parent, 'DryRun', true);
  if ~isempty(handleResult.classes)
    disp(['detected class   : ', handleResult.classes{1}.name]);
    disp(['try it           : ', handleResult.tryIt]);   % obj = Ctx(...)
  end

  % A C++ class header routes to ngen.cppclass; a '.fmu' path to the native FMU
  % import - both answered by 'Detect' with no toolchain.
  cppHeader = [parent, '/widget.hpp'];
  filewrite(cppHeader, {'class Widget {', 'public:', '  Widget(int w);', '  int area();', '};'});
  cppDet = ngen.wrap(cppHeader, 'Detect', true);
  fmuDet = ngen.wrap([parent, '/model.fmu'], 'Detect', true);
  disp(['C++ header  -> kind: ', cppDet.kind]);   % cpp
  disp(['.fmu path   -> kind: ', fmuDet.kind]);    % fmu

  rmdir(parent, 's');
catch e
  if isdir(parent)
    try, rmdir(parent, 's'); catch, end
  end
  rethrow(e);
end
disp('=== demo done ===');

% --- The real thing, in ONE command (needs cmake + a C compiler) -------------
% After compiling mylib into a static library, this single call generates the
% builtin module, wires the library, builds it, LOADS it and prints a summary -
% then you call the bound function straight away:
%
%   result = ngen.wrap('mylib.h', 'Name', 'mylib', 'Dest', tempdir(), ...
%       'Library', 'build/Release/mylib.lib', 'IncludeDir', 'include', ...
%       'Build', true);
%   y = mylib_add(int32(2), int32(3))     % 5   (the native code ran)
%
% Add 'Publish', true to also package a .nmz and publish it into your LOCAL
% registry (set NELSON_NMM_REGISTRY first to choose the registry.json).
%=============================================================================
