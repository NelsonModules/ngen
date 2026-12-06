%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% [decls, docs, defines] = ngen_parse_c_header(HEADERPATH)
%   Pre-tokenize a C header into a cellstr of top-level declarations, one entry
%   per declaration, whitespace-normalized and without the trailing ';'. This is
%   the lexical front end of the lightweight prototype parser; it performs the
%   cleanups documented in the Phase 3 design reference and does NOT interpret
%   the declarations (that is ngen_prototype_to_descriptor's job):
%     - strip /*...*/ and //... comments (string/char literals preserved so a
%       '//' or '/*' inside a literal is not mistaken for a comment), BUT keep
%       the association between a doc-comment (/** */, /*! */ or a run of ///
%       // ! lines) and the declaration that immediately follows it: such a
%       comment is replaced by a sentinel that travels with its declaration, so
%       DOCS{k} carries the raw doc-comment text preceding DECLS{k} (or '');
%     - collect object-like numeric #define constants into DEFINES before the
%       preprocessor lines are dropped;
%     - drop preprocessor lines (#include / #define / #ifdef / ...);
%     - unwrap extern "C" and extern "C" { ... } (inner declarations kept);
%     - strip storage/attribute/calling-convention wrappers
%       (extern, static, inline, __declspec(...), __attribute__((...)),
%        __cdecl/__stdcall/__fastcall, __inline);
%     - blank remaining string/char literal contents;
%     - join everything onto one logical line and split on top-level ';'
%       (paren/brace/bracket-depth aware, so ';' inside a struct body or an
%        argument list does not split a declaration).
%
%   DOCS is a cellstr parallel to DECLS (same length): DOCS{k} is the raw text
%   of the doc-comment immediately preceding DECLS{k}, or '' when none. For a
%   header with no doc-comments DECLS is byte-identical to the historical output
%   (no sentinel is ever inserted). DEFINES is a struct array {NAME, VALUE} of
%   object-like #define integer constants (function-like and expression macros
%   are ignored).
function [decls, docs, defines] = ngen_parse_c_header(HEADERPATH)
  src = fileread(char(HEADERPATH));
  src = strrep(src, sprintf('\r\n'), sprintf('\n'));
  src = strrep(src, sprintf('\r'), sprintf('\n'));
  [src, docTexts] = ngen_protect_comments(src);
  defines = ngen_extract_defines(src);
  src = ngen_drop_preprocessor_lines(src);
  src = ngen_unwrap_extern_c(src);
  src = ngen_strip_wrappers(src);
  src = ngen_blank_literals(src);
  % Collapse newlines and whitespace runs onto one logical line.
  src = regexprep(src, '\s+', ' ');
  frags = ngen_split_top_level_semicolons(src);
  decls = {};
  docs = {};
  for k = 1:numel(frags)
    [clean, docIdx] = ngen_extract_sentinel(frags{k});
    clean = strtrim(clean);
    if isempty(clean)
      continue;
    end
    decls{end + 1} = clean;
    if docIdx > 0 && docIdx <= numel(docTexts)
      docs{end + 1} = docTexts{docIdx};
    else
      docs{end + 1} = '';
    end
  end
end
%=============================================================================
% State-machine comment scanner that preserves string/char literals so comment
% delimiters inside literals are ignored. Non-doc comments are replaced by a
% space (internal newlines preserved so the preprocessor-line stripper still
% sees line structure). Doc-comments (/** */, /*! */, or a run of adjacent ///
% // ! lines) are replaced by a sentinel char(1)<index>char(1); their raw text
% is returned in DOCTEXTS, so the doc<->declaration association survives.
function [out, docTexts] = ngen_protect_comments(src)
  spans = ngen_scan_comments(src);
  docTexts = {};
  n = length(src);
  out = blanks(0);
  i = 1;
  s = 1;
  nspans = numel(spans);
  while i <= n
    if s <= nspans && i == spans(s).start
      sp = spans(s);
      seg = src(sp.start:sp.stop);
      nl = ngen_newlines_of(seg);
      if sp.isDoc
        if sp.docCont
          % continuation line of a doc-line run: drop, keep separating newlines.
          out = [out, ' ', nl];
        else
          docTexts{end + 1} = sp.docText;
          idx = numel(docTexts);
          out = [out, ' ', char(1), num2str(idx), char(1), ' ', nl];
        end
      else
        out = [out, ' ', nl];
      end
      i = sp.stop + 1;
      s = s + 1;
    else
      out(end + 1) = src(i);
      i = i + 1;
    end
  end
end
%=============================================================================
% Return a run of '\n' matching the number of newlines in TEXT (used to keep the
% line count of a multi-line comment so preprocessor-line stripping is intact).
function nl = ngen_newlines_of(text)
  nl = repmat(sprintf('\n'), 1, sum(text == sprintf('\n')));
end
%=============================================================================
% Scan SRC for comment spans, literal-aware. Returns a struct array sorted by
% start with fields: start, stop (inclusive indices in SRC), isDoc (logical),
% docCont (logical: a non-first line of an adjacent ///-doc run), docText (the
% combined normalized doc text on the FIRST span of a doc unit).
function spans = ngen_scan_comments(src)
  spans = struct('start', {}, 'stop', {}, 'isDoc', {}, 'docCont', {}, 'docText', {});
  n = length(src);
  state = 'normal';
  k = 1;
  while k <= n
    c = src(k);
    if k < n
      c2 = src(k + 1);
    else
      c2 = char(0);
    end
    switch state
      case 'normal'
        if c == '/' && c2 == '/'
          [stop, isDoc] = ngen_line_comment_extent(src, k);
          sp = struct('start', k, 'stop', stop, 'isDoc', isDoc, 'docCont', false, 'docText', '');
          spans(end + 1) = sp;
          k = stop + 1;
        elseif c == '/' && c2 == '*'
          [stop, isDoc] = ngen_block_comment_extent(src, k);
          sp = struct('start', k, 'stop', stop, 'isDoc', isDoc, 'docCont', false, 'docText', '');
          if isDoc
            sp.docText = ngen_normalize_block_doc(src(k:stop));
          end
          spans(end + 1) = sp;
          k = stop + 1;
        elseif c == '"'
          state = 'string'; k = k + 1;
        elseif c == ''''
          state = 'char'; k = k + 1;
        else
          k = k + 1;
        end
      case 'string'
        if c == '\'
          k = k + 2;
        elseif c == '"'
          state = 'normal'; k = k + 1;
        else
          k = k + 1;
        end
      case 'char'
        if c == '\'
          k = k + 2;
        elseif c == ''''
          state = 'normal'; k = k + 1;
        else
          k = k + 1;
        end
    end
  end
  spans = ngen_merge_doc_lines(spans, src);
end
%=============================================================================
% Extent [k..stop] of a // line comment starting at k. isDoc when it is /// or
% // ! (a Doxygen line comment).
function [stop, isDoc] = ngen_line_comment_extent(src, k)
  n = length(src);
  third = char(0);
  if k + 2 <= n
    third = src(k + 2);
  end
  isDoc = (third == '/') || (third == '!');
  stop = k + 1;
  j = k + 2;
  while j <= n && src(j) ~= sprintf('\n')
    stop = j;
    j = j + 1;
  end
end
%=============================================================================
% Extent [k..stop] of a /* block comment starting at k. isDoc when it opens with
% /** or /*! and is not the empty /**/.
function [stop, isDoc] = ngen_block_comment_extent(src, k)
  n = length(src);
  third = char(0);
  fourth = char(0);
  if k + 2 <= n
    third = src(k + 2);
  end
  if k + 3 <= n
    fourth = src(k + 3);
  end
  isDoc = ((third == '*') || (third == '!')) && ~((third == '*') && (fourth == '/'));
  stop = n;
  j = k + 2;
  while j <= n
    if src(j) == '*' && j < n && src(j + 1) == '/'
      stop = j + 1;
      break;
    end
    j = j + 1;
  end
end
%=============================================================================
% Merge adjacent /// (or // !) doc-line spans separated only by whitespace into
% one doc unit: the first keeps the combined docText, the rest are marked
% docCont (dropped on rebuild). Block docs and non-doc spans are unchanged.
function spans = ngen_merge_doc_lines(spans, src)
  k = 1;
  while k <= numel(spans)
    if spans(k).isDoc && ngen_span_is_line(spans(k), src)
      texts = {ngen_normalize_line_doc(src(spans(k).start:spans(k).stop))};
      j = k + 1;
      last = k;
      while j <= numel(spans) && spans(j).isDoc && ngen_span_is_line(spans(j), src) ...
          && ngen_only_ws_between(src, spans(last).stop, spans(j).start)
        texts{end + 1} = ngen_normalize_line_doc(src(spans(j).start:spans(j).stop));
        spans(j).docCont = true;
        last = j;
        j = j + 1;
      end
      spans(k).docText = strjoin(texts, sprintf('\n'));
    end
    k = k + 1;
  end
end
%=============================================================================
function tf = ngen_span_is_line(sp, src)
  tf = sp.start + 1 <= length(src) && src(sp.start) == '/' && src(sp.start + 1) == '/';
end
%=============================================================================
% True when src(a+1 .. b-1) is empty or only whitespace.
function tf = ngen_only_ws_between(src, a, b)
  tf = true;
  for k = a + 1:b - 1
    if ~isspace(src(k))
      tf = false;
      return
    end
  end
end
%=============================================================================
% Recover the sentinel doc index from a declaration fragment (0 when none) and
% return the fragment with every sentinel removed. Multiple sentinels keep the
% LAST index (the doc-comment closest to the declaration).
function [clean, docIdx] = ngen_extract_sentinel(frag)
  docIdx = 0;
  toks = regexp(frag, [char(1), '(\d+)', char(1)], 'tokens');
  for k = 1:numel(toks)
    docIdx = str2double(toks{k}{1});
  end
  clean = regexprep(frag, [char(1), '\d+', char(1)], ' ');
end
%=============================================================================
% Normalize a /** ... */ block doc-comment to plain text: drop the opener and
% closer and any leading ' * ' continuation marker on each line.
function txt = ngen_normalize_block_doc(raw)
  body = raw;
  body = regexprep(body, '^/\*[*!]', '');
  body = regexprep(body, '\*/$', '');
  lines = strsplit(body, sprintf('\n'));
  for k = 1:numel(lines)
    lines{k} = regexprep(lines{k}, '^\s*\*\s?', '');
    lines{k} = deblank(lines{k});
  end
  txt = strjoin(lines, sprintf('\n'));
end
%=============================================================================
% Normalize one /// or // ! doc-line to plain text (drop the marker).
function txt = ngen_normalize_line_doc(raw)
  txt = regexprep(raw, '^\s*//[/!]\s?', '');
  txt = deblank(txt);
end
%=============================================================================
% Collect object-like numeric #define constants: '#define NAME <integer>'. A
% function-like macro ('#define NAME(...)') or a non-integer body is ignored.
% Runs on the comment-stripped source so a '#define' inside a comment is not
% seen. Returns a struct array with fields NAME (char) and VALUE (double).
function defines = ngen_extract_defines(src)
  defines = struct('NAME', {}, 'VALUE', {});
  lines = strsplit(src, sprintf('\n'));
  for k = 1:numel(lines)
    ln = strtrim(lines{k});
    m = regexp(ln, '^#\s*define\s+([A-Za-z_][A-Za-z0-9_]*)\s+(.+)$', 'tokens', 'once');
    if isempty(m)
      continue;
    end
    name = m{1};
    body = strtrim(m{2});
    val = ngen_parse_int_literal(body);
    if isempty(val)
      continue;
    end
    defines(end + 1).NAME = name;
    defines(end).VALUE = val;
  end
end
%=============================================================================
% Parse a plain integer literal (optionally parenthesized, with an optional
% u/U/l/L suffix, decimal or 0x hex). Returns [] when BODY is not such a literal.
function val = ngen_parse_int_literal(body)
  val = [];
  s = strtrim(body);
  while ~isempty(s) && s(1) == '(' && s(end) == ')'
    s = strtrim(s(2:end - 1));
  end
  hx = regexp(s, '^0[xX]([0-9A-Fa-f]+)[uUlL]*$', 'tokens', 'once');
  if ~isempty(hx)
    val = hex2dec(hx{1});
    return
  end
  dc = regexp(s, '^([+-]?\d+)[uUlL]*$', 'tokens', 'once');
  if ~isempty(dc)
    val = str2double(dc{1});
  end
end
%=============================================================================
% Remove whole preprocessor lines (a line whose first non-blank char is '#').
function out = ngen_drop_preprocessor_lines(src)
  lines = strsplit(src, sprintf('\n'));
  kept = {};
  for k = 1:numel(lines)
    ln = lines{k};
    trimmed = strtrim(ln);
    if ~isempty(trimmed) && trimmed(1) == '#'
      continue;
    end
    kept{end + 1} = ln;
  end
  out = strjoin(kept, sprintf('\n'));
end
%=============================================================================
% Unwrap extern "C" and extern "C" { ... }. The braces of a wrapping block are
% turned into spaces so the inner prototypes stay at top level; a bare
% extern "C" (no block) token is simply removed.
function out = ngen_unwrap_extern_c(src)
  out = src;
  while true
    tok = regexp(out, 'extern\s*"C"', 'once');
    if isempty(tok)
      break;
    end
    s = regexp(out, 'extern\s*"C"', 'start', 'once');
    e = regexp(out, 'extern\s*"C"', 'end', 'once');
    rest = out(e + 1:end);
    % Look past whitespace for an opening brace.
    j = 1;
    while j <= length(rest) && isspace(rest(j))
      j = j + 1;
    end
    if j <= length(rest) && rest(j) == '{'
      % Blank the '{' and its matching '}'.
      openIdx = e + j;
      closeIdx = ngen_match_brace(out, openIdx);
      out(s:openIdx) = blanks(openIdx - s + 1);
      if closeIdx > 0
        out(closeIdx) = ' ';
      end
    else
      out(s:e) = blanks(e - s + 1);
    end
  end
end
%=============================================================================
% Index of the '}' matching the '{' at position openIdx (0 when unbalanced).
function closeIdx = ngen_match_brace(str, openIdx)
  closeIdx = 0;
  depth = 0;
  for k = openIdx:length(str)
    if str(k) == '{'
      depth = depth + 1;
    elseif str(k) == '}'
      depth = depth - 1;
      if depth == 0
        closeIdx = k;
        return
      end
    end
  end
end
%=============================================================================
% Strip storage-class / attribute / calling-convention wrappers. __declspec(...)
% and __attribute__((...)) are removed with their balanced parentheses.
function out = ngen_strip_wrappers(src)
  out = src;
  out = ngen_strip_balanced_call(out, '__declspec');
  out = ngen_strip_balanced_call(out, '__attribute__');
  out = regexprep(out, '\<extern\>', ' ');
  out = regexprep(out, '\<static\>', ' ');
  out = regexprep(out, '\<inline\>', ' ');
  out = regexprep(out, '\<__inline\>', ' ');
  out = regexprep(out, '\<__forceinline\>', ' ');
  out = regexprep(out, '\<__cdecl\>', ' ');
  out = regexprep(out, '\<__stdcall\>', ' ');
  out = regexprep(out, '\<__fastcall\>', ' ');
  out = regexprep(out, '\<__thiscall\>', ' ');
end
%=============================================================================
% Remove every "<name>( ... )" (or "<name>(( ... ))") occurrence, matching
% parentheses by depth so nested parens are handled.
function out = ngen_strip_balanced_call(src, name)
  out = src;
  while true
    s = regexp(out, ['\<', name, '\s*\('], 'start', 'once');
    if isempty(s)
      break;
    end
    % Find the first '(' at/after the match start.
    p = s;
    while out(p) ~= '('
      p = p + 1;
    end
    depth = 0;
    e = p;
    for k = p:length(out)
      if out(k) == '('
        depth = depth + 1;
      elseif out(k) == ')'
        depth = depth - 1;
        if depth == 0
          e = k;
          break;
        end
      end
    end
    out(s:e) = blanks(e - s + 1);
  end
end
%=============================================================================
% Blank the contents of any remaining string / char literals (keep the quotes),
% so default-argument literals never confuse the declaration splitter.
function out = ngen_blank_literals(src)
  out = regexprep(src, '"[^"]*"', '""');
  out = regexprep(out, '''[^'']*''', '''''');
end
%=============================================================================
% Split on top-level ';' (paren/brace/bracket-depth aware). Empty fragments are
% dropped; surviving fragments are trimmed.
function decls = ngen_split_top_level_semicolons(src)
  decls = {};
  depth = 0;
  buf = blanks(0);
  for k = 1:length(src)
    c = src(k);
    switch c
      case {'(', '{', '['}
        depth = depth + 1; buf(end + 1) = c;
      case {')', '}', ']'}
        depth = depth - 1; buf(end + 1) = c;
      case ';'
        if depth <= 0
          frag = strtrim(buf);
          if ~isempty(frag)
            decls{end + 1} = frag;
          end
          buf = blanks(0);
        else
          buf(end + 1) = c;
        end
      otherwise
        buf(end + 1) = c;
    end
  end
  frag = strtrim(buf);
  if ~isempty(frag)
    decls{end + 1} = frag;
  end
end
%=============================================================================
