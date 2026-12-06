%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% tokens = ngen_c_tokenize(TEXT)
%   Split a (comment-free, single-line) C declaration fragment into a cellstr of
%   tokens: identifiers/keywords ([A-Za-z_]\w*), integer literals (\d+), the
%   punctuation used by declarators (* ( ) [ ] , & . ...), and any other single
%   non-space character. Whitespace is discarded. This is a lexical helper for
%   the lightweight prototype parser; it does not understand C semantics.
function tokens = ngen_c_tokenize(TEXT)
  tokens = {};
  if ~ischar(TEXT) || isempty(TEXT)
    return
  end
  % '...' (ellipsis) first so it is not split into three dots; then identifiers,
  % integers, declarator punctuation, and a catch-all single character.
  pattern = '\.\.\.|[A-Za-z_][A-Za-z0-9_]*|\d+|[*()\[\],&]|\S';
  tokens = regexp(TEXT, pattern, 'match');
  if isempty(tokens)
    tokens = {};
  end
end
%=============================================================================
