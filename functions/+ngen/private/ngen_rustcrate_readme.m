%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% L = ngen_rustcrate_readme(NAME, DESCRIPTORS)
%   The README.md (a cellstr of lines) that ships inside a crate scaffolded by
%   ngen.rustcrate: how to fill in the stubs, build the library with cargo and
%   link it into a Nelson builtin through the LANGUAGE='rust' gateway path.
function L = ngen_rustcrate_readme(NAME, DESCRIPTORS)
  name = char(NAME);
  libName = strrep(name, '-', '_');
  L = {};
  L{end + 1} = ['# ', name];
  L{end + 1} = '';
  L{end + 1} = ['Rust `cdylib` / `staticlib` crate scaffolded by `ngen.rustcrate` (', ...
    num2str(numel(DESCRIPTORS)), ' function(s)).'];
  L{end + 1} = '';
  L{end + 1} = 'Each `#[no_mangle] pub extern "C"` function in `src/lib.rs` is a stub with a';
  L{end + 1} = '`unimplemented!()` body. Fill in the bodies, then build the library.';
  L{end + 1} = '';
  L{end + 1} = '## Build';
  L{end + 1} = '';
  L{end + 1} = '```';
  L{end + 1} = 'cargo build --release';
  L{end + 1} = '```';
  L{end + 1} = '';
  L{end + 1} = 'The library is produced under `target/release/` (a `.dll`/`.so`/`.dylib` for';
  L{end + 1} = 'the cdylib, a `.lib`/`.a` for the staticlib).';
  L{end + 1} = '';
  L{end + 1} = '## Bind into Nelson';
  L{end + 1} = '';
  L{end + 1} = 'Point `ngen.extension` at the header that declares these `extern "C"` symbols';
  L{end + 1} = 'and link the produced library, forcing the Rust linkage path:';
  L{end + 1} = '';
  L{end + 1} = '```';
  L{end + 1} = ['% result = ngen.extension(''', name, '.h'', ''', name, ''', tempdir(), ...'];
  L{end + 1} = ['%     ''Library'', ''target/release/', libName, '.lib'', ''Language'', ''rust'');'];
  L{end + 1} = '```';
  L{end + 1} = '';
  L{end + 1} = 'The Rust `extern "C"` symbols bind exactly like C ones (same C-linkage ABI).';
  L = L(:);
end
%=============================================================================
