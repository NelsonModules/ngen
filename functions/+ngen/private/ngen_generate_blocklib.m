%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen_generate_blocklib(NAME, TARGET, SPECS)
%   Emit the spec-driven artifacts of a multi-block nflow plugin library into
%   TARGET (already scaffolded from the embedded template): library.json,
%   <NAME>.cpp, blocks.js, one placeholder icon per block under icons/, and a
%   README block-list patch. SPECS is the normalized struct array returned by
%   ngen_parse_block_specs.
function ngen_generate_blocklib(name, target, specs, meta)
  if nargin < 4 || isempty(meta)
    meta = ngen_metadata_defaults();
  end
  target = ngen_fwd_slash(target);
  % library.json
  lib = ngen_blocklib_library_struct(name, specs, meta);
  ngen_txt_to_file(jsonencode(lib, 'PrettyPrint', true), [target, '/library.json']);
  % <NAME>.cpp
  ngen_txt_to_file(ngen_blocklib_cpp(name, specs), [target, '/', name, '.cpp']);
  % blocks.js
  ngen_txt_to_file(ngen_blocklib_blocks_js(name, specs), [target, '/blocks.js']);
  % icons/
  iconsDir = [target, '/icons'];
  if ~isdir(iconsDir)
    mkdir(iconsDir);
  end
  for k = 1:numel(specs)
    ngen_txt_to_file(ngen_blocklib_icon_svg(specs(k).label), [iconsDir, '/', specs(k).type, '.svg']);
  end
  % README block list.
  ngen_patch_readme(name, target, specs);
end
%=============================================================================
function ngen_patch_readme(name, target, specs)
  readme = [target, '/README.md'];
  if ~isfile(readme)
    return
  end
  content = fileread(readme);
  types = cell(1, numel(specs));
  for k = 1:numel(specs)
    types{k} = ['`', specs(k).type, '` (', specs(k).label, ')'];
  end
  listing = ['It ships ', int2str(numel(specs)), ' block(s): ', strjoin(types, ', '), '.'];
  old = ['It ships a single sample block, **Gain** (`', name, '_gain`): `y = gain * u`.'];
  if contains(content, old)
    content = strrep(content, old, listing);
  else
    content = [content, char(10), listing, char(10)];
  end
  ngen_txt_to_file(content, readme);
end
%=============================================================================
