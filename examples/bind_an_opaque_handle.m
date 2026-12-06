%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Bind an opaque-handle C API (create / use / free) with ngen.fromheader + ngen.gateway.
%
% Many C libraries expose an OPAQUE HANDLE: the public header forward-declares a
% struct (typedef struct Ctx Ctx;) and hands you a Ctx* from a constructor, which
% you pass back to every other call and finally free. The concrete struct is
% hidden in the .c file.
%
% ngen binds an opaque handle as a uint64 scalar holding the pointer value: an
% opaque parameter is read as a uint64 and cast back to the raw pointer; a
% returned handle is cast to a uint64 and returned. So a whole create/use/free
% API binds with NO hand-written shim. This demo is toolchain-free: it parses an
% opaque-handle header and shows the generated uint64 <-> pointer marshalling.
%=============================================================================
if ~ismodule('ngen')
  run([fileparts(mfilename('fullpathext')), '/../loader.m']);
end
%=============================================================================
disp('=== ngen demo: binding an opaque-handle C API ===');

% A minimal opaque-handle header: Ctx is incomplete (a handle), used through a
% pointer by a create / use / free API.
hdr = [tempdir(), 'ngen_demo_opaque_', createGUID(), '.h'];
filewrite(hdr, { ...
  'typedef struct Ctx Ctx;', ...
  'Ctx* ctx_new(int seed);', ...
  'int ctx_next(Ctx* ctx);', ...
  'void ctx_free(Ctx* ctx);' });

disp(['Parsing header: ', hdr]);
[D, report] = ngen.fromheader(hdr, 'Module', 'ctxlib');

disp(['Prototypes parsed : ', num2str(report.descriptorCount)]);
disp(['Clean (0 TODO)    : ', num2str(report.cleanCount)]);
disp(['Non-goal stubs    : ', num2str(report.stubCount)]);
disp(' ');

% The opaque typedef is understood (not a stub) and every handle parameter /
% return is bound with the opaque TYPE - the binding is CLEAN.
for k = 1:numel(D)
  f = D(k);
  disp(['function ', f.SYMBOL, ' (calling: ', f.CALLING, ')']);
  for j = 1:numel(f.VARIABLES)
    v = f.VARIABLES(j);
    disp(['    ', v.NAME, ' : ', v.TYPE, ' [', v.MODE, ']']);
  end
end

% Generate the gateway sources (toolchain-free) and show the uint64 <-> pointer
% marshalling for the constructor (returns a handle) and a using function (takes
% a handle).
dest = [tempdir(), 'ngen_demo_opaque_gen_', createGUID()];
mkdir(dest);
try
  ngen.gateway(D, dest);

  disp(' ');
  disp('--- ctx_new: the returned pointer is captured as a uint64 handle ---');
  ctxNew = fileread([dest, '/ctx_newBuiltin.cpp']);
  ngen_show_lines(ctxNew, {'extern void*', 'uintptr_t'});

  disp(' ');
  disp('--- ctx_next: the uint64 handle is cast back to the raw pointer ---');
  ctxNext = fileread([dest, '/ctx_nextBuiltin.cpp']);
  ngen_show_lines(ctxNext, {'extern int32', 'asUint64Scalar', '(void*)(uintptr_t)'});

  rmdir(dest, 's');
  delete(hdr);
catch e
  if isdir(dest)
    try, rmdir(dest, 's'); catch, end
  end
  if isfile(hdr)
    try, delete(hdr); catch, end
  end
  rethrow(e);
end

disp(' ');
disp('On the Nelson side the handle is a plain uint64 scalar:');
disp('    h = ctxlib.ctx_new(int32(41));   % a uint64 handle');
disp('    v = ctxlib.ctx_next(h);          % use the handle');
disp('    ctxlib.ctx_free(h);              % free the handle');
disp('=== demo done ===');
%=============================================================================
function ngen_show_lines(cppText, needles)
  lines = strsplit(cppText, char(10));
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
