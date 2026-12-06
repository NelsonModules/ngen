%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% From a flat C handle API to a Nelson object with ngen.extension 'ObjectApi'.
%
% Many C libraries expose a create / use / free API around an OPAQUE HANDLE:
%   typedef struct Ctx Ctx;
%   Ctx* ctx_create(int seed);  int ctx_get(Ctx*);  void ctx_set(Ctx*, int);
%   void ctx_destroy(Ctx*);
% ngen binds that as flat builtins carrying the handle as a uint64 scalar - but
% you would still juggle a raw handle by hand. With 'ObjectApi', ngen.extension
% DETECTS the class in the API and emits an idiomatic 'classdef Ctx < handle'
% facade next to the flat builtins, so the library becomes an object:
%   o = Ctx(41); o.set(7); o.get()   and   delete(o)   frees the native handle.
%
% This demo is toolchain-free: it detects the class and generates the classdef
% facade (no compiler needed). Compiling the module and driving the real object
% is the gated test tests/test_ngen_object_api_build.m.
%=============================================================================
if ~ismodule('ngen')
  run([fileparts(mfilename('fullpathext')), '/../loader.m']);
end
%=============================================================================
disp('=== ngen demo: from a C handle API to a Nelson object ===');

% The fixture header: a flat Ctx create / use / free API.
hdr = [fileparts(mfilename('fullpathext')), '/fixtures/ctx_object.h'];
disp(['Header: ', hdr]);

dest = [tempdir(), 'ngen_demo_objectapi_', createGUID()];
mkdir(dest);
try
  % Generate the flat builtins AND detect + emit the object facade.
  r = ngen.extension(hdr, 'ctxdemo', dest, 'ObjectApi', true);

  disp(' ');
  disp(['Detected classes : ', num2str(numel(r.classes))]);
  for k = 1:numel(r.classes)
    ci = r.classes{k};
    members = {};
    for j = 1:numel(ci.methods)
      members{end + 1} = ci.methods{j}.member;
    end
    if ci.hasDestructor
      raii = 'RAII auto-free on delete()';
    else
      raii = 'no destructor (no auto-free)';
    end
    disp(['  class ', ci.name, ' (handle ', ci.handle_type, ')']);
    disp(['    constructors : ', num2str(numel(ci.constructors))]);
    disp(['    methods      : ', strjoin(members, ', ')]);
    disp(['    lifetime     : ', raii]);
  end
  if ~isempty(r.flatFunctions)
    disp(['  stayed flat    : ', strjoin(r.flatFunctions, ', ')]);
  end

  % Show the key lines of the generated classdef facade.
  disp(' ');
  disp('--- generated functions/@Ctx/Ctx.m (excerpt) ---');
  cls = fileread(r.classdefFiles{1});
  ngen_show_lines(cls, {'classdef Ctx', 'obj.handle_ = ctx_create', ...
    'function result = get', 'ctx_get(obj.handle_', 'function set', ...
    'ctx_set(obj.handle_', 'function delete', 'ctx_destroy(obj.handle_)'});

  rmdir(dest, 's');
catch e
  if isdir(dest)
    try, rmdir(dest, 's'); catch, end
  end
  rethrow(e);
end

disp(' ');
disp('After building the module and addmodule, the object is driven natively:');
disp('    o = Ctx(int32(41));   % ctx_create, stores a uint64 handle');
disp('    o.set(int32(7));      % ctx_set(handle, 7)');
disp('    o.get()               % ctx_get(handle) -> 7');
disp('    delete(o);            % RAII: ctx_destroy(handle) frees the object');
disp('=== demo done ===');
%=============================================================================
function ngen_show_lines(clsText, needles)
  lines = strsplit(clsText, char(10));
  for k = 1:numel(lines)
    for n = 1:numel(needles)
      if ~isempty(strfind(lines{k}, needles{n}))
        disp(['    ', strtrim(lines{k})]);
        break;
      end
    end
  end
end
%=============================================================================
