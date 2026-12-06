%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Tests for ngen.rustcrate - scaffold a Rust cdylib/staticlib crate whose
% extern "C" entry points match an ngen descriptor. The GENERATION is
% toolchain-free (asserted always); the real cargo build is gated on cargo
% being on PATH.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
% (1) Generation from a C header: Cargo.toml + src/lib.rs with matching stubs.
%=============================================================================
work = strrep([tempdir(), 'ngen_rc_', createGUID()], '\', '/');
try
  mkdir(work);
  h = [work, '/mylib.h'];
  filewrite(h, { ...
    'int add(int a, int b);', ...
    'double scale(double x, double factor);', ...
    'void fill(double* out, int n);', ...
    'unsigned long make(void);'});

  r = ngen.rustcrate(h, 'mylib', work);
  assert_isequal(r.name, 'mylib');
  assert_isequal(r.crate, [work, '/mylib']);
  assert_istrue(isfile([r.crate, '/Cargo.toml']));
  assert_istrue(isfile([r.crate, '/src/lib.rs']));
  assert_istrue(isfile([r.crate, '/README.md']));
  assert_isequal(numel(r.functions), 4);

  cargo = fileread([r.crate, '/Cargo.toml']);
  assert_istrue(contains(cargo, 'name = "mylib"'));
  assert_istrue(contains(cargo, 'crate-type = ["cdylib", "staticlib"]'));

  lib = fileread([r.crate, '/src/lib.rs']);
  assert_istrue(contains(lib, '#[no_mangle]'));
  assert_istrue(contains(lib, 'pub extern "C" fn add(a: i32, b: i32) -> i32'));
  assert_istrue(contains(lib, 'pub extern "C" fn scale(x: f64, factor: f64) -> f64'));
  assert_istrue(contains(lib, 'pub extern "C" fn fill(out: *mut f64, n: i32)'));
  assert_istrue(contains(lib, 'unimplemented!('));

  % Every function is in scope here.
  for k = 1:numel(r.functions)
    assert_istrue(r.functions(k).supported, ['unexpected unsupported: ', r.functions(k).symbol]);
  end

  rmdir(work, 's');
catch ex
  if isdir(work), try, rmdir(work, 's'); catch, end, end
  rethrow(ex);
end
%=============================================================================
% (2) Out-of-scope function -> a COMMENTED stub, crate still coherent.
%     Force a by-reference descriptor (out of scope for the Rust scaffold).
%=============================================================================
work2 = strrep([tempdir(), 'ngen_rc2_', createGUID()], '\', '/');
try
  mkdir(work2);
  h = [work2, '/lib2.h'];
  filewrite(h, {'int add(int a, int b);', 'double scale(double x, double f);'});
  d = ngen.fromheader(h, 'Module', 'lib2');
  d(1).CALLING = 'byref';      % force out-of-scope on the first function
  r = ngen.rustcrate(d, 'lib2', work2);
  assert_isequal(numel(r.functions), 2);
  assert_isfalse(r.functions(1).supported);
  assert_istrue(~isempty(r.functions(1).reason));
  assert_istrue(r.functions(2).supported);
  lib = fileread([r.crate, '/src/lib.rs']);
  assert_istrue(contains(lib, '// SKIPPED add:'));
  assert_istrue(contains(lib, 'pub extern "C" fn scale'));
  rmdir(work2, 's');
catch ex
  if isdir(work2), try, rmdir(work2, 's'); catch, end, end
  rethrow(ex);
end
%=============================================================================
% (3) DryRun writes nothing; Force overwrites.
%=============================================================================
work3 = strrep([tempdir(), 'ngen_rc3_', createGUID()], '\', '/');
try
  mkdir(work3);
  h = [work3, '/lib3.h'];
  filewrite(h, {'int f(int a);'});
  rp = ngen.rustcrate(h, 'lib3', work3, 'DryRun', true);
  assert_istrue(rp.dryRun);
  assert_isfalse(isdir([work3, '/lib3']));
  assert_istrue(iscell(rp.files) && ~isempty(rp.files));

  ngen.rustcrate(h, 'lib3', work3);
  assert_istrue(isdir([work3, '/lib3']));
  % Overwrite without Force -> error.
  assert_istrue(startsWith(ngen_rustcrate_error_id('ngen.rustcrate(x, ''lib3'', y)', h, work3), 'ngen:targetAlreadyExists'));
  % Force succeeds.
  rF = ngen.rustcrate(h, 'lib3', work3, 'Force', true);
  assert_istrue(isdir(rF.crate));
  rmdir(work3, 's');
catch ex
  if isdir(work3), try, rmdir(work3, 's'); catch, end, end
  rethrow(ex);
end
%=============================================================================
% (4) Error identifiers.
%=============================================================================
work4 = strrep([tempdir(), 'ngen_rc4_', createGUID()], '\', '/');
try
  mkdir(work4);
  % Non-existent header.
  assert_istrue(startsWith(ngen_rustcrate_error_id('ngen.rustcrate(''%NOPE%.h'', ''k'', y)', '', work4), 'ngen:existingFileExpected'));
  % Non-existent Dest.
  h = [work4, '/ok.h'];
  filewrite(h, {'int f(int a);'});
  assert_istrue(startsWith(ngen_rustcrate_error_id('ngen.rustcrate(x, ''k'', ''%NOPE%'')', h), 'ngen:existingDirectoryExpected'));
  rmdir(work4, 's');
catch ex
  if isdir(work4), try, rmdir(work4, 's'); catch, end, end
  rethrow(ex);
end
%=============================================================================
% (5) GATED cargo build: the generated crate compiles into a real library.
%     Runs only when cargo is on PATH.
%=============================================================================
[cargoStatus, ~] = system('cargo --version');
if cargoStatus == 0
  work5 = strrep([tempdir(), 'ngen_rc5_', createGUID()], '\', '/');
  try
    mkdir(work5);
    h = [work5, '/built.h'];
    filewrite(h, {'int add(int a, int b);', 'double scale(double x, double factor);'});
    r = ngen.rustcrate(h, 'builtcrate', work5, 'Build', true);
    assert_istrue(r.cargo);
    assert_istrue(r.built, 'cargo build should have succeeded on the generated crate');
    assert_istrue(iscell(r.artifact) && ~isempty(r.artifact));
    % At least one real library artifact exists on disk.
    found = false;
    for k = 1:numel(r.artifact)
      if isfile(r.artifact{k})
        found = true;
      end
    end
    assert_istrue(found, 'no built library artifact found on disk');
    rmdir(work5, 's');
  catch ex
    if isdir(work5), try, rmdir(work5, 's'); catch, end, end
    rethrow(ex);
  end
else
  disp('cargo not on PATH; the gated Rust build is skipped.');
end
%=============================================================================
% Evaluate EXPR (which may reference the locals x and y) and return the error id.
function id = ngen_rustcrate_error_id(expr, x, y) %#ok<INUSD>
  id = '';
  try
    eval(expr);
  catch ex
    id = ex.identifier;
  end
end
%=============================================================================
