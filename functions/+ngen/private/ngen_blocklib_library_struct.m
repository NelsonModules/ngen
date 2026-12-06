%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% lib = ngen_blocklib_library_struct(NAME, SPECS)
% lib = ngen_blocklib_library_struct(NAME, SPECS, META)
%   Build the struct that jsonencode renders into library.json for a multi-block
%   nflow plugin library named NAME. "blocks" is a CELL array (one scalar struct
%   per block) so a single-block library still encodes as a JSON array. The
%   optional META struct (fields Author / License / Description / Version, each
%   empty for "unset") overrides comment / license / version and adds an optional
%   "author"; when META is omitted or all-default the output is byte-identical.
function lib = ngen_blocklib_library_struct(name, specs, meta)
  if nargin < 3 || isempty(meta)
    meta = ngen_metadata_defaults();
  end
  comment = ngen_default_description('nflow');
  license = 'LGPL-3.0-or-later';
  version = '1.0.0';
  author = '';
  if isfield(meta, 'Description') && ~isempty(meta.Description)
    comment = char(meta.Description);
  end
  if isfield(meta, 'License') && ~isempty(meta.License)
    license = char(meta.License);
  end
  if isfield(meta, 'Version') && ~isempty(meta.Version)
    version = char(meta.Version);
  end
  if isfield(meta, 'Author') && ~isempty(meta.Author)
    author = char(meta.Author);
  end
  lib = struct();
  lib.id = name;
  lib.title = name;
  lib.comment = comment;
  lib.license = license;
  lib.version = version;
  if ~isempty(author)
    lib.author = author;
  end
  lib.format = 'nflow-1';
  lib.native = name;
  blocks = cell(1, numel(specs));
  for k = 1:numel(specs)
    blocks{k} = ngen_one_block_struct(specs(k));
  end
  lib.blocks = blocks;
end
%=============================================================================
function b = ngen_one_block_struct(s)
  b = struct();
  b.type = s.type;
  b.label = s.label;
  b.icon = ['icons/', s.type, '.svg'];
  b.phases = s.phases(:)';
  b.width = s.width;
  b.height = s.height;
  b.inputs = ngen_ports_cell(s.inports);
  b.outputs = ngen_ports_cell(s.outports);
  b.defaultParams = ngen_default_params_struct(s.params);
end
%=============================================================================
function c = ngen_ports_cell(ports)
  c = cell(1, numel(ports));
  for k = 1:numel(ports)
    c{k} = struct('x', ports(k).x, 'y', ports(k).y, 'side', ports(k).side);
  end
end
%=============================================================================
function dp = ngen_default_params_struct(params)
  dp = struct();
  for k = 1:numel(params)
    dp.(params(k).name) = params(k).default;
  end
end
%=============================================================================
