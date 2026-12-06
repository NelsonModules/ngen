%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen.fromheader resolves simple local typedef aliases (typedef <base> <name>;)
% before mapping the C type. A simple typedef is consumed (not reported as a
% stub); an opaque-handle typedef (typedef struct Ctx Ctx;) is now UNDERSTOOD
% and consumed (it declares an opaque handle TYPE); only a function-pointer
% typedef stays a non-goal stub.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
hdr = [tempdir(), 'ngen_td_', createGUID(), '.h'];
try
  src = { ...
    'typedef double real_t;', ...
    'typedef unsigned long ulong_t;', ...
    'typedef int32_t myint;', ...
    'typedef real_t real_alias;', ...          % chained: real_alias -> real_t -> double
    'typedef struct Opaque handle_t;', ...      % opaque-handle typedef: consumed
    'typedef void (*cb_t)(int);', ...           % function-pointer typedef: non-goal
    'real_t td_scale(real_t v, real_alias f);', ...
    'ulong_t td_widen(myint v);' };
  filewrite(hdr, src);

  [D, report] = ngen.fromheader(hdr, 'Module', 'td');

  % Two functions bind; only the function-pointer typedef is stubbed; the three
  % simple typedefs AND the opaque-handle typedef are consumed (not stubs).
  assert_isequal(report.descriptorCount, 2);
  assert_isequal(report.stubCount, 1);

  % --- td_scale: real_t/real_alias resolve to double. -----------------------
  f = ngen_td_fun(D, 'td_scale');
  v = ngen_td_var(f, 'v'); assert_isequal(v.TYPE, 'double'); assert_isequal(v.MODE, 'input');
  v = ngen_td_var(f, 'f'); assert_isequal(v.TYPE, 'double');
  v = ngen_td_var(f, 'td_scale_result'); assert_isequal(v.TYPE, 'double');

  % --- td_widen: myint -> int32_t -> int32; ulong_t -> unsigned long -> uint32.
  f = ngen_td_fun(D, 'td_widen');
  v = ngen_td_var(f, 'v'); assert_isequal(v.TYPE, 'int32');
  v = ngen_td_var(f, 'td_widen_result'); assert_isequal(v.TYPE, 'uint32');
  assert_istrue(~isempty(v.TODO));   % platform-width TODO on unsigned long

  % --- The function-pointer typedef is stubbed; the opaque-handle typedef is
  %     consumed (understood as an opaque handle TYPE), so it is NOT a stub. ----
  assert_istrue(ngen_td_stub(report.stubs, 'cb_t'));
  assert_isfalse(ngen_td_stub(report.stubs, 'handle_t'));

  delete(hdr);
catch ex
  if isfile(hdr)
    delete(hdr);
  end
  rethrow(ex);
end
%=============================================================================
function f = ngen_td_fun(D, nelsonName)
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
function v = ngen_td_var(f, varName)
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
function tf = ngen_td_stub(stubs, needle)
  tf = false;
  for k = 1:numel(stubs)
    if ~isempty(strfind(stubs(k).SIGNATURE, needle))
      tf = true;
      return
    end
  end
end
%=============================================================================
