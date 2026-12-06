%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% c = ngen_blocks_to_cell(BLOCKS)
%   Normalize the decoded "blocks" value of a library.json into a cell array of
%   scalar block structs. jsondecode yields a scalar struct for one block, a
%   struct array for several blocks with identical fields, and a cell array of
%   structs when the blocks declare different fields; all three are accepted.
function c = ngen_blocks_to_cell(blocks)
  c = {};
  if iscell(blocks)
    c = blocks;
  elseif isstruct(blocks)
    for k = 1:numel(blocks)
      c{end + 1} = blocks(k);
    end
  end
end
%=============================================================================
