%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen_move_tree(SRC, DST)
%   Move the directory tree rooted at SRC to DST (a directory rename): the tree
%   is recreated under DST with mkdir + per-file copyfile, then SRC is removed.
%   This deliberately avoids movefile/copyfile on a whole directory, whose
%   recursive path handling is unreliable across platforms; copying file by
%   file into explicit destination paths is portable.
function ngen_move_tree(src, dst)
  src = ngen_fwd_slash(src);
  dst = ngen_fwd_slash(dst);
  ngen_copy_tree(src, dst);
  rmdir(src, 's');
end
%=============================================================================
function ngen_copy_tree(src, dst)
  if ~isdir(dst)
    mkdir(dst);
  end
  entries = dir(src);
  for k = 1:numel(entries)
    nm = entries(k).name;
    if strcmp(nm, '.') || strcmp(nm, '..')
      continue
    end
    s = [src, '/', nm];
    d = [dst, '/', nm];
    if entries(k).isdir
      ngen_copy_tree(s, d);
    else
      [ok, msg] = copyfile(s, d);
      if ~ok
        error('ngen:renameFailed', 'could not copy %s: %s', s, msg);
      end
    end
  end
end
%=============================================================================
