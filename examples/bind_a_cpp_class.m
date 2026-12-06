%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Bind a C++ class into a Nelson classdef with ngen.cppclass (parse + generate).
%
% ngen.cppclass wraps the public C++ class(es) of a header into a Nelson
% 'classdef < handle': it parses the class with clang, generates an extern "C"
% shim (<Class>_new / <Class>_<method> / <Class>_delete), a gateway that carries
% the object as an opaque uint64 handle, and a classdef so you write the idiomatic
%   c = Counter(int32(41));  c.next();  c.add(int32(2), int32(3));
%
% This demo is SELF-GATED: ngen.cppclass requires clang.cindex (the libclang
% python binding). When it cannot be provisioned the verb raises
% ngen:clangRequired and this demo prints a skip note and returns, so it is
% safe to run everywhere. It does NOT build (no compiler needed here): it parses
% and generates the module sources only.
%=============================================================================
if ~ismodule('ngen')
  run([fileparts(mfilename('fullpathext')), '/../loader.m']);
end
%=============================================================================
disp('=== ngen demo: binding a C++ class into a Nelson classdef ===');

% A tiny C++ class: a constructor, two scalar methods and a destructor.
workDir = [tempdir(), 'ngen_demo_cppclass_', createGUID()];
mkdir(workDir);
hdr = [workDir, '/counter.hpp'];
filewrite(hdr, { ...
  'class Counter {', ...
  '    int v;', ...
  'public:', ...
  '    Counter(int s);', ...
  '    int next();', ...
  '    int add(int a, int b);', ...
  '    ~Counter();', ...
  '};' });

dest = [workDir, '/dest'];
mkdir(dest);

try
  disp(['Parsing header: ', hdr]);
  r = ngen.cppclass(hdr, 'counterdemo', dest);
catch ex
  if strcmp(ex.identifier, 'ngen:clangRequired')
    disp('clang.cindex is not available; skipping the C++ class demo.');
    disp('  Install the libclang wheel into the configured Python to run it:');
    disp('    pyenv(''Version'', ''<path-to-python>'');  % configure Python');
    disp('    % ngen.cppclass then auto-installs libclang on first use.');
    rmdir(workDir, 's');
    disp('=== demo done (skipped) ===');
    return
  end
  rmdir(workDir, 's');
  rethrow(ex);
end

cd = r.classes{1};
disp(' ');
disp(['Bound class      : ', cd.cpp_class]);
disp(['Constructor(s)   : ', num2str(numel(cd.constructors))]);
disp(['Method(s) bound  : ', num2str(numel(cd.methods))]);
disp(['Destructor       : ', num2str(cd.destructor.present)]);
disp(['Member(s) skipped: ', num2str(numel(cd.skipped))]);
disp(' ');

disp('Generated extern "C" shim builtins:');
for k = 1:numel(r.descriptors)
  disp(['    ', r.descriptors(k).NELSON_NAME]);
end
disp(' ');

disp('Generated classdef wrapper (first lines):');
cls = fileread(r.classdefFiles{1});
lines = strsplit(cls, char(10));
for k = 1:min(9, numel(lines))
  disp(['    ', lines{k}]);
end

rmdir(workDir, 's');

disp(' ');
disp('With a compiler you would add ''Build'', true and then, from Nelson:');
disp('    c = Counter(int32(41));   % construct the native object');
disp('    c.next()                  % 42  (drives the real C++ method)');
disp('    c.add(int32(2), int32(3)) % 5');
disp('    delete(c)                 % runs the C++ destructor');
disp('=== demo done ===');
%=============================================================================
