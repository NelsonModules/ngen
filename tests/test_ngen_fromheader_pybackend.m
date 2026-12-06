%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% <--PYTHON ENVIRONMENT REQUIRED-->
%=============================================================================
% ngen.fromheader 'Backend' option: the optional full-fidelity pycparser python
% backend resolves what the pure-.m regex parser cannot (pointee-const vs
% pointer-const, typedef-resolved bases, precisely classified function pointers,
% captured struct/enum decls), while the default Backend='m' stays byte-identical
% and Doxygen intent is still merged through the python path. Gated on the
% preflight: the <--PYTHON ENVIRONMENT REQUIRED--> tag skips when no Python is
% configured; an inline guard skips cleanly when pycparser is unavailable.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
% Inline preflight guard: if pycparser cannot be imported, skip cleanly (do not
% trigger an install inside a test). On the CI/dev machine it is present, so the
% assertions below RUN.
have_pycparser = true;
try
  pyrun('import pycparser');
catch
  have_pycparser = false;
end
if ~have_pycparser
  disp('pycparser not available; skipping the python-backend assertions.');
  return
end
%=============================================================================
hdr = [tempdir(), 'ngen_pyb_', createGUID(), '.h'];
try
  src = { ...
    'typedef double real_t;', ...
    'typedef real_t real_alias;', ...              % typedef chain real_alias -> real_t -> double
    'typedef struct Point { int x; int y; } Point;', ...
    'typedef void (*cb_t)(int);', ...              % function-pointer typedef
    '/**', ...
    ' * @brief Copy a source buffer to a destination.', ...
    ' * @param[out] dst the destination', ...
    ' * @param[in] src the source', ...
    ' * @param[in] n the element count', ...
    ' */', ...
    'void pyb_copy(double* dst, const double* src, int n);', ...
    'void pyb_constptr(double * const x, int n);', ...  % const POINTER to mutable data -> in_out
    'void pyb_ptrconst(const double * x, int n);', ...  % pointer to CONST data -> input
    'real_alias pyb_chain(real_alias v);', ...          % typedef chain resolves to double
    'Point* pyb_make(int x, int y);', ...               % struct-returning-by-pointer
    'void pyb_withcb(cb_t callback, int n);' };         % function-pointer parameter
  filewrite(hdr, src);

  % --- Backend 'm' (default parser): today's output, unchanged. --------------
  [Dm, Rm] = ngen.fromheader(hdr, 'Module', 'pyb', 'Backend', 'm');
  assert_isequal(Rm.backend, 'm');
  % The .m parser cannot tell a const pointer from a pointer-to-const: it sees
  % the bare 'const' token and marks BOTH as input.
  vm = pyb_var(Dm, 'pyb_constptr', 'x');
  assert_isequal(vm.MODE, 'input');
  vm = pyb_var(Dm, 'pyb_ptrconst', 'x');
  assert_isequal(vm.MODE, 'input');

  % --- Backend 'python': full-fidelity. --------------------------------------
  [Dp, Rp] = ngen.fromheader(hdr, 'Module', 'pyb', 'Backend', 'python');
  assert_isequal(Rp.backend, 'python');

  % (1) Pointee-const distinction: a const POINTER to mutable data is in_out
  %     (the .m parser wrongly said input); a pointer to CONST data stays input.
  vp = pyb_var(Dp, 'pyb_constptr', 'x');
  assert_isequal(vp.TYPE, 'double_array');
  assert_isequal(vp.MODE, 'in_out');               % <-- cleaner than the .m 'input'
  vp = pyb_var(Dp, 'pyb_ptrconst', 'x');
  assert_isequal(vp.MODE, 'input');

  % (2) A typedef chain (real_alias -> real_t -> double) is fully resolved.
  vp = pyb_var(Dp, 'pyb_chain', 'v');
  assert_isequal(vp.TYPE, 'double');
  vp = pyb_var(Dp, 'pyb_chain', 'pyb_chain_result');
  assert_isequal(vp.TYPE, 'double');

  % (3) Doxygen @param[out]/[in] still drive MODE + descriptions via the python
  %     path (pycparser strips comments; the .m Doxygen intent is merged back).
  vp = pyb_var(Dp, 'pyb_copy', 'dst');
  assert_isequal(vp.MODE, 'output');
  vp = pyb_var(Dp, 'pyb_copy', 'src');
  assert_isequal(vp.MODE, 'input');
  assert_isequal(vp.DESCRIPTION, 'the source');

  % (4) A function-pointer parameter is precisely classified: stubbed with a
  %     reason that NAMES the parameter (the .m parser only sees an unknown type).
  assert_istrue(pyb_stub_names(Rp.stubs, 'pyb_withcb', 'callback'));

  % (5) Struct declarations are captured into the report for later struct codegen.
  assert_istrue(numel(Rp.structs) >= 1);
  assert_istrue(pyb_has_struct(Rp.structs, 'Point'));

  % (6) The struct-returning-by-pointer is stubbed (no invented struct codegen),
  %     so it is not silently dropped.
  assert_istrue(pyb_stub_of(Rp.stubs, 'pyb_make'));

  % --- Backend 'auto': picks python here (preflight passes). ------------------
  [~, Ra] = ngen.fromheader(hdr, 'Module', 'pyb', 'Backend', 'auto');
  assert_isequal(Ra.backend, 'python');

  % --- AutoInstall false + python present still uses python (no install run). -
  [~, Rn] = ngen.fromheader(hdr, 'Module', 'pyb', 'Backend', 'python', 'AutoInstall', false);
  assert_isequal(Rn.backend, 'python');

  delete(hdr);
catch ex
  if isfile(hdr)
    delete(hdr);
  end
  rethrow(ex);
end
%=============================================================================
% The default backend (no 'Backend' option) is the .m parser, byte-identical to
% the historical behavior.
hdr2 = [tempdir(), 'ngen_pyb2_', createGUID(), '.h'];
try
  filewrite(hdr2, {'int pyb_add(int a, int b);'});
  [~, Rd] = ngen.fromheader(hdr2, 'Module', 'pyb2');
  assert_isequal(Rd.backend, 'm');
  delete(hdr2);
catch ex
  if isfile(hdr2)
    delete(hdr2);
  end
  rethrow(ex);
end
%=============================================================================
function v = pyb_var(D, fn, vn)
  v = [];
  for k = 1:numel(D)
    if strcmp(D(k).NELSON_NAME, fn)
      for j = 1:numel(D(k).VARIABLES)
        if strcmp(D(k).VARIABLES(j).NAME, vn)
          v = D(k).VARIABLES(j);
          return
        end
      end
    end
  end
  error(['variable not found: ', fn, '.', vn]);
end
%=============================================================================
function tf = pyb_stub_of(stubs, needle)
  tf = false;
  for k = 1:numel(stubs)
    if ~isempty(strfind(stubs(k).SIGNATURE, needle))
      tf = true;
      return
    end
  end
end
%=============================================================================
function tf = pyb_stub_names(stubs, fnNeedle, paramNeedle)
  tf = false;
  for k = 1:numel(stubs)
    if ~isempty(strfind(stubs(k).SIGNATURE, fnNeedle)) && ...
        ~isempty(strfind(stubs(k).REASON, paramNeedle))
      tf = true;
      return
    end
  end
end
%=============================================================================
function tf = pyb_has_struct(structs, name)
  tf = false;
  for k = 1:numel(structs)
    if strcmp(char(structs(k).name), name)
      tf = true;
      return
    end
  end
end
%=============================================================================
