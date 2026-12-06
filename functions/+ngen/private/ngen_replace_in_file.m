%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% changed = ngen_replace_in_file(PATH, PATTERNS, REPLACEMENTS)
%   Read the text file PATH, apply each literal strrep(PATTERNS{i},
%   REPLACEMENTS{i}) in order, and write the result back only when it changed.
%   Missing files and patterns that do not occur are no-ops, so the operation is
%   idempotent. Returns whether the file content changed.
function changed = ngen_replace_in_file(path, patterns, replacements)
  changed = false;
  if ~isfile(path)
    return
  end
  content = fileread(path);
  updated = content;
  for k = 1:numel(patterns)
    updated = strrep(updated, patterns{k}, replacements{k});
  end
  if ~strcmp(updated, content)
    ngen_txt_to_file(updated, path);
    changed = true;
  end
end
%=============================================================================
