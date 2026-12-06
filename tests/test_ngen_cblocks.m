%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Toolchain-free test for ngen.cblocks: turn the scalar C functions of a header
% into nflow blocks. Given
%     double dbl(double x);
%     double addd(double a, double b);
%     void   noop(int* p);
% assert the generated library.json exposes blocks 'dbl' (1 in / 1 out) and
% 'addd' (2 in / 1 out), that <NAME>.cpp calls the native symbols, that 'noop'
% is skipped with a reason, and that ngen.doctor accepts the library.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
NAME = 'cbmath';
destParent = strrep([tempdir(), 'test_ngen_cblocks_', createGUID()], '\', '/');
try
  mkdir(destParent);

  header = [destParent, '/mathmaps.h'];
  filewrite(header, { ...
    '#ifndef MATHMAPS_H', ...
    '#define MATHMAPS_H', ...
    'double dbl(double x);', ...
    'double addd(double a, double b);', ...
    'void noop(int* p);', ...
    '#endif' });

  res = ngen.cblocks(header, NAME, destParent);
  created = strrep(res.library, '\', '/');
  assert_isequal(created, [destParent, '/', NAME]);

  % --- Plugin tree (an nflow library, not a classic Nelson module). ----------
  assert_istrue(isfile([created, '/library.json']));
  assert_istrue(isfile([created, '/', NAME, '.cpp']));
  assert_istrue(isfile([created, '/CMakeLists.txt']));
  assert_istrue(isfile([created, '/blocks.js']));
  assert_isfalse(isfile([created, '/module.json']));

  % --- library.json: blocks dbl (1 in) and addd (2 in), one output each. -----
  lib = jsondecode([created, '/library.json'], '-file');
  assert_isequal(char(lib.native), NAME);
  types = {};
  for k = 1:numel(lib.blocks)
    types{end + 1} = char(lib.blocks(k).type);
  end
  assert_istrue(any(strcmp(types, 'dbl')));
  assert_istrue(any(strcmp(types, 'addd')));
  assert_isfalse(any(strcmp(types, 'noop')));
  assert_isequal(port_count(block_of(lib, 'dbl').inputs), 1);
  assert_isequal(port_count(block_of(lib, 'dbl').outputs), 1);
  assert_isequal(port_count(block_of(lib, 'addd').inputs), 2);
  assert_isequal(port_count(block_of(lib, 'addd').outputs), 1);

  % --- result reports the created blocks and the skipped function + reason. ---
  assert_istrue(any(strcmp(res.blocks, 'dbl')));
  assert_istrue(any(strcmp(res.blocks, 'addd')));
  assert_isequal(numel(res.skipped), 1);
  assert_isequal(res.skipped(1).function, 'noop');
  assert_istrue(~isempty(res.skipped(1).reason));
  assert_istrue(contains(lower(res.skipped(1).reason), 'void'));

  % --- <NAME>.cpp calls the native symbols and includes the header. ----------
  cpp = fileread([created, '/', NAME, '.cpp']);
  assert_istrue(contains(cpp, '#include "mathmaps.h"'));
  assert_istrue(contains(cpp, 'extern "C" {'));
  assert_istrue(contains(cpp, 'handle_dbl'));
  assert_istrue(contains(cpp, 'handle_addd'));
  % The native calls read the ports, cast, and invoke the C symbols.
  assert_istrue(contains(cpp, 'dbl(static_cast<double>(in0))'));
  assert_istrue(contains(cpp, 'addd(static_cast<double>(in0), static_cast<double>(in1))'));
  assert_istrue(contains(cpp, 'getInput(ctx, b.nid, 0, 0.0)'));
  assert_istrue(contains(cpp, 'nfGetBlockHandlers'));
  % No @NGEN_NAME@ token survives the render.
  assert_isfalse(contains(cpp, '@NGEN_NAME@'));

  % --- CMakeLists wires the header include dir into the plugin target. --------
  cmake = fileread([created, '/CMakeLists.txt']);
  assert_istrue(contains(cmake, 'ngen.cblocks'));
  assert_istrue(contains(cmake, 'target_include_directories'));

  % --- doctor accepts the generated library against the nflow schema. --------
  r = ngen.doctor(created);
  assert_istrue(r.ok);
  assert_istrue(isempty(r.errors));

  % --- Exclude drops a function from the binding. -----------------------------
  res2 = ngen.cblocks(header, 'cbmath2', destParent, 'Exclude', 'addd');
  assert_istrue(any(strcmp(res2.blocks, 'dbl')));
  assert_isfalse(any(strcmp(res2.blocks, 'addd')));

  % --- A header with no scalar map raises a clear error. ----------------------
  onlyptr = [destParent, '/onlyptr.h'];
  filewrite(onlyptr, {'void noop(int* p);'});
  msg = '';
  try
    ngen.cblocks(onlyptr, 'cbnone', destParent);
  catch ex
    msg = ex.identifier;
  end
  assert_istrue(startsWith(msg, 'ngen:noScalarBlocks'));

  rmdir(destParent, 's');
catch ex
  if isdir(destParent)
    rmdir(destParent, 's');
  end
  rethrow(ex);
end
%=============================================================================
function b = block_of(lib, type)
  b = [];
  for k = 1:numel(lib.blocks)
    if strcmp(char(lib.blocks(k).type), type)
      b = lib.blocks(k);
      return
    end
  end
end
%=============================================================================
function n = port_count(ports)
  if isempty(ports)
    n = 0;
  elseif iscell(ports)
    n = numel(ports);
  elseif isstruct(ports)
    n = numel(ports);
  else
    n = numel(ports);
  end
end
%=============================================================================
