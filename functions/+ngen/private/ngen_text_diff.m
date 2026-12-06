%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% txt = ngen_text_diff(OLDSTR, NEWSTR, LABEL)
%   A compact unified-style line diff between OLDSTR (the on-disk content) and
%   NEWSTR (the regenerated content). Lines removed from OLDSTR are prefixed with
%   '-', lines added in NEWSTR with '+', context lines with ' '. LABEL names the
%   file in the '--- a/LABEL' / '+++ b/LABEL' header. Returns the empty char when
%   the two texts are identical (after normalising line endings). The line
%   matching is a classic longest-common-subsequence, adequate for the small
%   generated artifacts ngen produces.
function txt = ngen_text_diff(oldStr, newStr, label)
  oldStr = local_normalize(oldStr);
  newStr = local_normalize(newStr);
  if strcmp(oldStr, newStr)
    txt = '';
    return
  end
  a = local_lines(oldStr);
  b = local_lines(newStr);
  ops = local_lcs_ops(a, b);
  out = {};
  out{end + 1} = ['--- a/', char(label)];
  out{end + 1} = ['+++ b/', char(label)];
  for k = 1:numel(ops)
    op = ops{k};
    switch op{1}
      case 'keep'
        out{end + 1} = ['  ', op{2}];
      case 'del'
        out{end + 1} = ['- ', op{2}];
      case 'add'
        out{end + 1} = ['+ ', op{2}];
    end
  end
  txt = strjoin(out, char(10));
end
%=============================================================================
function s = local_normalize(s)
  s = strrep(char(s), [char(13), char(10)], char(10));
  s = strrep(s, char(13), char(10));
end
%=============================================================================
function lines = local_lines(s)
  if isempty(s)
    lines = {};
    return
  end
  lines = strsplit(s, char(10), 'CollapseDelimiters', false);
  lines = lines(:)';
end
%=============================================================================
% Longest-common-subsequence backtrace turned into a keep/del/add op list.
function ops = local_lcs_ops(a, b)
  n = numel(a);
  m = numel(b);
  L = zeros(n + 1, m + 1);
  for i = n:-1:1
    for j = m:-1:1
      if strcmp(a{i}, b{j})
        L(i, j) = L(i + 1, j + 1) + 1;
      else
        L(i, j) = max(L(i + 1, j), L(i, j + 1));
      end
    end
  end
  ops = {};
  i = 1;
  j = 1;
  while i <= n && j <= m
    if strcmp(a{i}, b{j})
      ops{end + 1} = {'keep', a{i}};
      i = i + 1;
      j = j + 1;
    elseif L(i + 1, j) >= L(i, j + 1)
      ops{end + 1} = {'del', a{i}};
      i = i + 1;
    else
      ops{end + 1} = {'add', b{j}};
      j = j + 1;
    end
  end
  while i <= n
    ops{end + 1} = {'del', a{i}};
    i = i + 1;
  end
  while j <= m
    ops{end + 1} = {'add', b{j}};
    j = j + 1;
  end
end
%=============================================================================
