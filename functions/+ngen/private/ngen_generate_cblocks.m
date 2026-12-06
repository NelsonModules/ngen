%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen_generate_cblocks(NAME, TARGET, SPECS, META, INCLUDES, SOURCES, LIBS, INCDIRS)
%   Emit the artifacts of a native-C-function nflow block plugin (ngen.cblocks)
%   into TARGET (already scaffolded from the embedded nflow template):
%   library.json, <NAME>.cpp (native-call handlers), blocks.js, one placeholder
%   icon per block, and a CMakeLists.txt patch that wires the C library in.
%
%   SPECS   normalized block spec struct array (from ngen_parse_block_specs) with
%           the extra native fields nativeSymbol / nativeReturnType /
%           nativeArgTypes attached.
%   INCLUDES cellstr of header basenames the plugin #includes (extern "C").
%   SOURCES  cellstr of C/C++ source files compiled into the plugin target.
%   LIBS     cellstr of prebuilt library files linked into the plugin target.
%   INCDIRS  cellstr of include directories added to the plugin target.
function ngen_generate_cblocks(name, target, specs, meta, includes, sources, libs, incDirs)
  target = ngen_fwd_slash(target);
  % library.json (reuses the multi-block library-struct builder).
  lib = ngen_blocklib_library_struct(name, specs, meta);
  ngen_txt_to_file(jsonencode(lib, 'PrettyPrint', true), [target, '/library.json']);
  % <NAME>.cpp with native-call handlers and the library header includes.
  ngen_txt_to_file(ngen_blocklib_cpp(name, specs, includes), [target, '/', name, '.cpp']);
  % blocks.js and icons (reuse the block-library renderers / icon builder).
  ngen_txt_to_file(ngen_blocklib_blocks_js(name, specs), [target, '/blocks.js']);
  iconsDir = [target, '/icons'];
  if ~isdir(iconsDir)
    mkdir(iconsDir);
  end
  for k = 1:numel(specs)
    ngen_txt_to_file(ngen_blocklib_icon_svg(specs(k).label), [iconsDir, '/', specs(k).type, '.svg']);
  end
  % CMakeLists.txt: append the native library wiring to the scaffolded plugin
  % build (the plugin target is already defined earlier in the file).
  ngen_patch_cblocks_cmake(name, target, sources, libs, incDirs);
end
%=============================================================================
function ngen_patch_cblocks_cmake(name, target, sources, libs, incDirs)
  cmakePath = [target, '/CMakeLists.txt'];
  if ~isfile(cmakePath)
    return
  end
  L = {};
  L{end + 1} = '';
  L{end + 1} = '# =============================================================================';
  L{end + 1} = ['# ngen.cblocks ', ngen_version(), ': native C library wiring for ', name, '.'];
  L{end + 1} = '#';
  L{end + 1} = ['# Extends the ', name, ' plugin target defined above with the bound C library:'];
  L{end + 1} = '# its header include dir(s), the source file(s) compiled into the plugin, and';
  L{end + 1} = '# the prebuilt library file(s) linked in, so the native symbols resolve.';
  L{end + 1} = '# =============================================================================';
  if ~isempty(incDirs)
    L{end + 1} = ['target_include_directories(', name, ' PRIVATE'];
    for k = 1:numel(incDirs)
      L{end + 1} = ['    "', ngen_fwd_slash(incDirs{k}), '"'];
    end
    L{end + 1} = ')';
  end
  if ~isempty(sources)
    L{end + 1} = ['target_sources(', name, ' PRIVATE'];
    for k = 1:numel(sources)
      L{end + 1} = ['    "', ngen_fwd_slash(sources{k}), '"'];
    end
    L{end + 1} = ')';
  end
  if ~isempty(libs)
    L{end + 1} = ['target_link_libraries(', name, ' PRIVATE'];
    for k = 1:numel(libs)
      L{end + 1} = ['    "', ngen_fwd_slash(libs{k}), '"'];
    end
    L{end + 1} = ')';
  end
  L{end + 1} = '';
  content = fileread(cmakePath);
  ngen_txt_to_file([content, char(10), strjoin(L, char(10))], cmakePath);
end
%=============================================================================
