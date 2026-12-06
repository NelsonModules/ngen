%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen.fromheader accepts a user 'Typemap' registry (struct or JSON file) that
% maps a C base-type spelling onto an ngen TYPE (or an opaque/skip marker), with
% precedence user typemap > resolved typedef > built-in table. With no Typemap
% the mapping is byte-identical to before.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
hdr = [tempdir(), 'ngen_tm_', createGUID(), '.h'];
try
  src = { ...
    'double add(double a, double b);', ...          % plain: control, unchanged
    'real_t rt_scale(real_t v);', ...               % library alias, NO typedef
    'void buf_scale(real_t* x, int n);', ...        % alias + pointer -> array
    'size_t sizer(size_t c);', ...              % override a built-in default
    'void handle_use(MyHandle h);' };               % opaque struct/handle name
  filewrite(hdr, src);

  % --- Baseline (no typemap): real_t / MyHandle are unknown -> stubbed; size_t
  %     defaults to uint64 with a platform-width TODO. -------------------------
  [D0, R0] = ngen.fromheader(hdr, 'Module', 'tm');
  f = tm_fun(D0, 'add');
  assert_isequal(numel(f.VARIABLES), 3);
  assert_isequal(tm_var(f, 'a').TYPE, 'double');
  assert_isequal(tm_var(f, 'add_result').TYPE, 'double');
  f = tm_fun(D0, 'sizer');
  assert_isequal(tm_var(f, 'c').TYPE, 'uint64');
  assert_istrue(~isempty(tm_var(f, 'c').TODO));      % width TODO
  assert_istrue(tm_stub(R0.stubs, 'rt_scale'));          % unknown real_t
  assert_istrue(tm_stub(R0.stubs, 'handle_use'));        % unknown MyHandle

  % --- With a Typemap struct: remap the aliases and override the built-in. ----
  tm = struct('real_t', 'double', 'size_t', 'int64', 'MyHandle', 'opaque');
  [D, R] = ngen.fromheader(hdr, 'Module', 'tm', 'Typemap', tm);

  % real_t resolves to double even though there is NO typedef in the header.
  f = tm_fun(D, 'rt_scale');
  assert_isequal(tm_var(f, 'v').TYPE, 'double');
  assert_isequal(tm_var(f, 'v').MODE, 'input');
  assert_isequal(tm_var(f, 'rt_scale_result').TYPE, 'double');
  assert_istrue(isempty(tm_var(f, 'v').TODO));           % a mapped type is clean

  % A pointer to a mapped scalar becomes its _array variant.
  f = tm_fun(D, 'buf_scale');
  assert_isequal(tm_var(f, 'x').TYPE, 'double_array');

  % size_t is a built-in stdint default (uint64 + TODO); the user typemap wins,
  % giving int64 with NO width TODO.
  f = tm_fun(D, 'sizer');
  assert_isequal(tm_var(f, 'c').TYPE, 'int64');
  assert_isequal(tm_var(f, 'sizer_result').TYPE, 'int64');
  assert_istrue(isempty(tm_var(f, 'c').TODO));

  % The opaque handle now BINDS: 'MyHandle' maps to the opaque uint64 handle
  % TYPE, so handle_use is a real descriptor (no stub, no shim).
  assert_isfalse(tm_stub(R.stubs, 'handle_use'));
  f = tm_fun(D, 'handle_use');
  assert_isequal(tm_var(f, 'h').TYPE, 'opaque');
  assert_isequal(tm_var(f, 'h').MODE, 'input');
  assert_istrue(isempty(tm_var(f, 'h').TODO));           % a mapped type is clean

  % The plain 'add' is byte-identical with and without the typemap.
  assert_isequal(tm_fun(D, 'add'), tm_fun(D0, 'add'));

  % --- A 'skip' marker still opts out (function stubbed, documented reason). --
  tm2 = struct('MyHandle', 'skip');
  [~, R2] = ngen.fromheader(hdr, 'Module', 'tm', 'Typemap', tm2);
  assert_istrue(tm_reason_has(R2.stubs, 'handle_use', 'skip'));

  % --- Same map supplied as a JSON file path. --------------------------------
  jsonPath = [tempdir(), 'ngen_tm_', createGUID(), '.json'];
  filewrite(jsonPath, jsonencode(tm));
  D3 = ngen.fromheader(hdr, 'Module', 'tm', 'Typemap', jsonPath);
  assert_isequal(tm_var(tm_fun(D3, 'rt_scale'), 'v').TYPE, 'double');
  assert_isequal(tm_var(tm_fun(D3, 'sizer'), 'c').TYPE, 'int64');
  delete(jsonPath);

  % --- An invalid target value is a clear configuration error. ---------------
  msg = '';
  try
    ngen.fromheader(hdr, 'Module', 'tm', 'Typemap', struct('real_t', 'not_a_type'));
  catch ex
    msg = ex.identifier;
  end
  assert_istrue(startsWith(msg, 'ngen:invalidTypemap'));

  delete(hdr);
catch ex
  if isfile(hdr)
    delete(hdr);
  end
  rethrow(ex);
end
%=============================================================================
function f = tm_fun(D, name)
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
function v = tm_var(f, name)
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
function tf = tm_stub(stubs, needle)
  tf = false;
  for k = 1:numel(stubs)
    if ~isempty(strfind(stubs(k).SIGNATURE, needle))
      tf = true;
      return
    end
  end
end
%=============================================================================
function tf = tm_reason_has(stubs, needle, reasonNeedle)
  tf = false;
  for k = 1:numel(stubs)
    if ~isempty(strfind(stubs(k).SIGNATURE, needle)) && ~isempty(strfind(stubs(k).REASON, reasonNeedle))
      tf = true;
      return
    end
  end
end
%=============================================================================
