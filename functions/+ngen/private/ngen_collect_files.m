%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% files = ngen_collect_files(ROOTDIR, EXTS)
%   Recursively collect, in sorted order, every regular file under ROOTDIR whose
%   lower-cased extension is listed in the cellstr EXTS (e.g. {'.m', '.cpp'}).
%   Returns a cellstr of forward-slashed absolute-ish paths.
function files = ngen_collect_files(rootDir, exts)
  files = {};
  rootDir = ngen_fwd_slash(rootDir);
  entries = dir(rootDir);
  names = {};
  for k = 1:numel(entries)
    if ~(strcmp(entries(k).name, '.') || strcmp(entries(k).name, '..'))
      names{end + 1} = entries(k).name;
    end
  end
  names = sort(names);
  for k = 1:numel(names)
    nm = names{k};
    p = [rootDir, '/', nm];
    if isdir(p)
      files = [files, ngen_collect_files(p, exts)];
    else
      dotpos = strfind(nm, '.');
      if ~isempty(dotpos)
        ext = lower(nm(dotpos(end):end));
        if any(strcmp(exts, ext))
          files{end + 1} = p;
        end
      end
    end
  end
end
%=============================================================================
