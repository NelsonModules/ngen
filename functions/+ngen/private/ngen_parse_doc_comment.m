%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% doc = ngen_parse_doc_comment(RAWTEXT)
%   Parse a normalized doc-comment (as returned by ngen_parse_c_header, already
%   stripped of its /** */, /*! */ or /// // ! markers) into a struct:
%     brief       function-level description (from @brief and any leading free
%                 text, joined) - char, '' when absent
%     returnDesc  the @return / @returns description - char, '' when absent
%     params      struct array {NAME, DIR, DESC}: DIR is 'input' | 'output' |
%                 'in_out' | '' (no direction given), from @param[in|out|in,out].
%   Supported Doxygen tags (either @tag or \tag): @brief, @param, @return,
%   @returns. A parameter direction may be glued (@param[in]) or spaced
%   (@param [in]); 'in,out' and 'inout' both mean in_out. Continuation lines
%   (no leading tag, before a blank line) extend the current tag's text.
function doc = ngen_parse_doc_comment(RAWTEXT)
  doc = struct('brief', '', 'returnDesc', '', ...
    'params', struct('NAME', {}, 'DIR', {}, 'DESC', {}));
  if isempty(RAWTEXT)
    return
  end
  lines = strsplit(RAWTEXT, sprintf('\n'));
  briefParts = {};
  target = 'brief';        % 'brief' | 'return' | 'param' | 'none'
  paramIdx = 0;
  for k = 1:numel(lines)
    ln = strtrim(lines{k});
    if isempty(ln)
      % A blank line ends the current paragraph; only free text keeps flowing
      % into brief, so stop accumulating until the next tag or text.
      if strcmp(target, 'brief')
        target = 'brief_break';
      else
        target = 'none';
      end
      continue;
    end
    tag = regexp(ln, '^[@\\]([A-Za-z]+)', 'tokens', 'once');
    if ~isempty(tag)
      name = lower(tag{1});
      switch name
        case 'brief'
          rest = strtrim(regexprep(ln, '^[@\\]brief\s*', ''));
          briefParts{end + 1} = rest;
          target = 'brief';
        case 'param'
          [pname, pdir, pdesc, ok] = ngen_parse_param_line(ln);
          if ok
            doc.params(end + 1) = struct('NAME', pname, 'DIR', pdir, 'DESC', pdesc);
            paramIdx = numel(doc.params);
            target = 'param';
          else
            target = 'none';
          end
        case {'return', 'returns'}
          rest = strtrim(regexprep(ln, '^[@\\](return|returns)\s*', ''));
          doc.returnDesc = rest;
          target = 'return';
        otherwise
          % Any other tag (@details, @note, @see, ...) ends the paragraph.
          target = 'none';
      end
    else
      % Continuation line: extend the active target.
      switch target
        case 'brief'
          briefParts{end + 1} = ln;
        case 'return'
          doc.returnDesc = ngen_join_text(doc.returnDesc, ln);
        case 'param'
          if paramIdx >= 1
            doc.params(paramIdx).DESC = ngen_join_text(doc.params(paramIdx).DESC, ln);
          end
        otherwise
          % 'none' / 'brief_break': ignore trailing prose.
      end
    end
  end
  doc.brief = strtrim(strjoin(briefParts, ' '));
end
%=============================================================================
% Parse a '@param[dir] name desc' / '\param name desc' line. ok=false when no
% parameter name can be read.
function [pname, pdir, pdesc, ok] = ngen_parse_param_line(ln)
  pname = '';
  pdir = '';
  pdesc = '';
  ok = false;
  m = regexp(ln, '^[@\\]param\s*(\[[^\]]*\])?\s*([A-Za-z_][A-Za-z0-9_]*)\s*(.*)$', 'tokens', 'once');
  if isempty(m)
    return
  end
  pdir = ngen_normalize_dir(m{1});
  pname = m{2};
  pdesc = strtrim(m{3});
  ok = true;
end
%=============================================================================
% Map a bracketed direction spec ('[in]', '[out]', '[in,out]', '[inout]') onto
% an ngen MODE. An absent / unrecognized spec yields '' (no direction).
function mode = ngen_normalize_dir(bracket)
  mode = '';
  if isempty(bracket)
    return
  end
  inner = lower(regexprep(bracket, '[\[\]\s]', ''));
  switch inner
    case 'in'
      mode = 'input';
    case 'out'
      mode = 'output';
    case {'in,out', 'inout', 'out,in'}
      mode = 'in_out';
  end
end
%=============================================================================
function out = ngen_join_text(a, b)
  if isempty(a)
    out = b;
  else
    out = [a, ' ', b];
  end
end
%=============================================================================
