%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% paths = ngen_plan_template_paths(TEMPLATEDIR, DESTDIR, TOKENNAMES, TOKENVALUES)
%   Compute, WITHOUT writing anything, the destination paths that
%   ngen_render_template would create when rendering the tree rooted at
%   TEMPLATEDIR into DESTDIR (same token substitution in path components and
%   same trailing '.in' stripping on file names). Returns a cellstr containing
%   DESTDIR itself, every rendered subdirectory, and every rendered file, with
%   forward slashes. Used to back the DryRun option of the scaffolding verbs.
function paths = ngen_plan_template_paths(templateDir, destDir, tokenNames, tokenValues)
  if ~isdir(templateDir)
    error('ngen:templateNotFound', 'Template directory not found.');
  end
  paths = {ngen_fwd_slash(destDir)};
  paths = ngen_plan_recurse(templateDir, destDir, tokenNames, tokenValues, paths);
end
%=============================================================================
function paths = ngen_plan_recurse(templateDir, destDir, tokenNames, tokenValues, paths)
  entries = dir(templateDir);
  for k = 1:numel(entries)
    entryName = entries(k).name;
    if strcmp(entryName, '.') || strcmp(entryName, '..')
      continue;
    end
    srcPath = [templateDir, '/', entryName];
    outName = ngen_plan_substitute(entryName, tokenNames, tokenValues);
    if entries(k).isdir
      childDest = [destDir, '/', outName];
      paths{end + 1} = ngen_fwd_slash(childDest);
      paths = ngen_plan_recurse(srcPath, childDest, tokenNames, tokenValues, paths);
    else
      if length(outName) >= 3 && strcmp(outName(end-2:end), '.in')
        outName = outName(1:end-3);
      end
      paths{end + 1} = ngen_fwd_slash([destDir, '/', outName]);
    end
  end
end
%=============================================================================
function out = ngen_plan_substitute(in, tokenNames, tokenValues)
  out = in;
  for k = 1:numel(tokenNames)
    out = strrep(out, tokenNames{k}, tokenValues{k});
  end
end
%=============================================================================
