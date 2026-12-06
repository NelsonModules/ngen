%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen_render_template(TEMPLATEDIR, DESTDIR, TOKENNAMES, TOKENVALUES)
%   Recursively copy the tree rooted at TEMPLATEDIR into DESTDIR, substituting
%   tokens in both file contents and path components, and stripping a trailing
%   '.in' extension from each generated file name. TOKENNAMES and TOKENVALUES
%   are cell arrays of the same length (e.g. {'@NGEN_NAME@'} and {'mymod'}).
function ngen_render_template(templateDir, destDir, tokenNames, tokenValues)
  if ~isdir(templateDir)
    error('ngen:templateNotFound', 'Template directory not found.');
  end
  if ~isdir(destDir)
    mkdir(destDir);
  end
  entries = dir(templateDir);
  for k = 1:numel(entries)
    entryName = entries(k).name;
    if strcmp(entryName, '.') || strcmp(entryName, '..')
      continue;
    end
    srcPath = [templateDir, '/', entryName];
    outName = ngen_substitute_tokens(entryName, tokenNames, tokenValues);
    if entries(k).isdir
      ngen_render_template(srcPath, [destDir, '/', outName], tokenNames, tokenValues);
    else
      if length(outName) >= 3 && strcmp(outName(end-2:end), '.in')
        outName = outName(1:end-3);
      end
      content = fileread(srcPath);
      content = ngen_substitute_tokens(content, tokenNames, tokenValues);
      ngen_txt_to_file(content, [destDir, '/', outName]);
    end
  end
end
%=============================================================================
function out = ngen_substitute_tokens(in, tokenNames, tokenValues)
  out = in;
  for k = 1:numel(tokenNames)
    out = strrep(out, tokenNames{k}, tokenValues{k});
  end
end
%=============================================================================
