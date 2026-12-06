%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Toolchain-free tests for the flagship ngen.wrap verb. Exercise the DETECTION
% and ROUTING (the one command that points at a target and decides what it is)
% WITHOUT a compiler, clang, an FMU runtime or nmm: the DryRun plan for a C
% header, the ObjectApi auto-detection, the directory scan, the 'Detect'
% short-circuit for a C++ header and a '.fmu' path, and the public error
% identifiers for bad input. The real build/load/publish round-trips are the
% gated tests test_ngen_wrap_build and test_ngen_wrap_publish.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
% (1) DryRun on a plain C header: kind = 'c', a plan + descriptors, write nothing.
%=============================================================================
parent = strrep([tempdir(), 'ngen_wrap_', createGUID()], '\', '/');
try
  mkdir(parent);
  header = [parent, '/mylib.h'];
  filewrite(header, { ...
    'int mylib_add(int a, int b);', ...
    'double mylib_scale(double x, double factor);' });

  r = ngen.wrap(header, 'Name', 'wrapc', 'Dest', parent, 'DryRun', true);
  assert_isequal(r.kind, 'c');
  assert_istrue(r.dryRun);
  assert_isequal(numel(r.descriptors), 2);
  assert_isequal(r.module, [parent, '/wrapc']);
  assert_isfalse(isdir([parent, '/wrapc']));         % DryRun wrote nothing
  assert_istrue(~isempty(r.tryIt));                  % a "try it" hint
  assert_istrue(iscell(r.summary) && ~isempty(r.summary));

  % Default NAME derives from the header basename when 'Name' is omitted.
  r2 = ngen.wrap(header, 'Dest', parent, 'DryRun', true);
  assert_isequal(r2.module, [parent, '/mylib']);

  rmdir(parent, 's');
catch ex
  if isdir(parent), try, rmdir(parent, 's'); catch, end, end
  rethrow(ex);
end
%=============================================================================
% (2) ObjectApi auto-detection on a flat C handle API (create / use / free):
%     the DryRun plan reports the detected class and the "try it" is a ctor.
%=============================================================================
parentOa = strrep([tempdir(), 'ngen_wrap_oa_', createGUID()], '\', '/');
try
  mkdir(parentOa);
  header = [parentOa, '/ctx.h'];
  filewrite(header, { ...
    'typedef struct Ctx Ctx;', ...
    'Ctx* ctx_create(int seed);', ...
    'int ctx_get(Ctx* c);', ...
    'void ctx_set(Ctx* c, int v);', ...
    'void ctx_destroy(Ctx* c);' });

  r = ngen.wrap(header, 'Name', 'ctxmod', 'Dest', parentOa, 'DryRun', true);
  assert_isequal(r.kind, 'c');
  assert_istrue(~isempty(r.classes));                % Ctx auto-detected
  assert_isequal(r.classes{1}.name, 'Ctx');
  assert_isequal(r.tryIt, 'obj = Ctx(...)');

  % Forcing ObjectApi off suppresses the class facade.
  rOff = ngen.wrap(header, 'Name', 'ctxmod', 'Dest', parentOa, 'ObjectApi', false, 'DryRun', true);
  assert_istrue(isempty(rOff.classes));

  rmdir(parentOa, 's');
catch ex
  if isdir(parentOa), try, rmdir(parentOa, 's'); catch, end, end
  rethrow(ex);
end
%=============================================================================
% (3) Directory target: the header (and a sibling library) are discovered.
%=============================================================================
parentDir = strrep([tempdir(), 'ngen_wrap_dir_', createGUID()], '\', '/');
try
  mkdir(parentDir);
  src = [parentDir, '/src'];
  mkdir(src);
  filewrite([src, '/thing.h'], {'int thing_do(int a);'});
  filewrite([src, '/libthing.a'], {''});             % a stand-in library file

  det = ngen.wrap(src, 'Detect', true);
  assert_isequal(det.kind, 'c');
  assert_isequal(det.header, [src, '/thing.h']);
  assert_istrue(~isempty(det.library));
  assert_istrue(~isempty(strfind(det.library{1}, 'libthing.a')));

  rmdir(parentDir, 's');
catch ex
  if isdir(parentDir), try, rmdir(parentDir, 's'); catch, end, end
  rethrow(ex);
end
%=============================================================================
% (4) Detection short-circuit: a C++ class header -> 'cpp'; a '.fmu' path ->
%     'fmu' (no clang, no FMU runtime touched).
%=============================================================================
parentCpp = strrep([tempdir(), 'ngen_wrap_cpp_', createGUID()], '\', '/');
try
  mkdir(parentCpp);
  cppHeader = [parentCpp, '/widget.hpp'];
  filewrite(cppHeader, { ...
    'class Widget {', ...
    'public:', ...
    '  Widget(int w);', ...
    '  int area();', ...
    '};' });
  detCpp = ngen.wrap(cppHeader, 'Detect', true);
  assert_isequal(detCpp.kind, 'cpp');

  % A '.h' that declares a class is also routed to cpp.
  cppH = [parentCpp, '/gadget.h'];
  filewrite(cppH, {'namespace ns { class Gadget { public: int f(); }; }'});
  detCppH = ngen.wrap(cppH, 'Detect', true);
  assert_isequal(detCppH.kind, 'cpp');

  % 'Language','c' forces the C route even for a class-looking header.
  detForced = ngen.wrap(cppH, 'Language', 'c', 'Detect', true);
  assert_isequal(detForced.kind, 'c');

  % A '.fmu' path is detected as an FMU without the file having to exist.
  detFmu = ngen.wrap([parentCpp, '/model.fmu'], 'Detect', true);
  assert_isequal(detFmu.kind, 'fmu');

  rmdir(parentCpp, 's');
catch ex
  if isdir(parentCpp), try, rmdir(parentCpp, 's'); catch, end, end
  rethrow(ex);
end
%=============================================================================
% (5) FMU route without nflow_fmi loaded raises a clear ngen:* error.
%=============================================================================
if ~ismodule('nflow_fmi')
  fmuPath = strrep([tempdir(), 'ngen_wrap_', createGUID(), '.fmu'], '\', '/');
  filewrite(fmuPath, {''});
  assert_istrue(startsWith(ngen_wrap_error_id('ngen.wrap(x)', fmuPath), 'ngen:moduleRequired'));
  delete(fmuPath);
end
%=============================================================================
% (6) Argument validation identifiers.
%=============================================================================
validationParent = strrep([tempdir(), 'ngen_wrapv_', createGUID()], '\', '/');
try
  mkdir(validationParent);

  % Empty target -> ngen:invalidTarget.
  assert_istrue(startsWith(ngen_wrap_error_id('ngen.wrap('''')', ''), 'ngen:invalidTarget'));

  % Unsupported extension -> ngen:unsupportedTarget.
  badTarget = [validationParent, '/thing.txt'];
  filewrite(badTarget, {'not a header'});
  assert_istrue(startsWith(ngen_wrap_error_id('ngen.wrap(x)', badTarget), 'ngen:unsupportedTarget'));

  % Empty directory (no header) -> ngen:noHeaderInDirectory.
  emptyDir = [validationParent, '/empty'];
  mkdir(emptyDir);
  assert_istrue(startsWith(ngen_wrap_error_id('ngen.wrap(x)', emptyDir), 'ngen:noHeaderInDirectory'));

  % Bad 'Language' -> ngen:invalidLanguage.
  goodHeader = [validationParent, '/ok.h'];
  filewrite(goodHeader, {'int f(int a);'});
  assert_istrue(startsWith(ngen_wrap_error_id('ngen.wrap(x, ''Language'', ''rust'', ''Detect'', true)', goodHeader), 'ngen:invalidLanguage'));

  % Non-existent 'Dest' -> ngen:existingDirectoryExpected.
  badDest = [validationParent, '/nope'];
  assert_istrue(startsWith(ngen_wrap_error_id('ngen.wrap(x, ''Dest'', y, ''DryRun'', true)', ...
    goodHeader, badDest), 'ngen:existingDirectoryExpected'));

  rmdir(validationParent, 's');
catch ex
  if isdir(validationParent), try, rmdir(validationParent, 's'); catch, end, end
  rethrow(ex);
end
%=============================================================================
% Evaluate EXPR (which may reference the locals x and y) and return the
% identifier of the error it raises, or '' when it does not raise. Keeps the id
% assertions robust against dynamic message text.
function id = ngen_wrap_error_id(expr, x, y) %#ok<INUSD>
  id = '';
  try
    eval(expr);
  catch ex
    id = ex.identifier;
  end
end
%=============================================================================
