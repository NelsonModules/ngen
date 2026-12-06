%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% s = ngen_cpp_stl_type(SPELLING)
%   Classify a C++ type SPELLING as one of the BOUNDED STL container types
%   ngen.cppclass marshals across the Nelson boundary. Returns a struct s:
%     is_stl     true when SPELLING is a supported std::string / std::vector<T>.
%     kind       'string' | 'vector' | '' (when is_stl is false).
%     elem_cpp   the vector element C++ type spelling (e.g. 'double'); '' for a
%                string.
%     elem_ngen  the vector element ngen scalar TYPE (e.g. 'double'); 'int8' for
%                a string (its bytes). '' when not applicable.
%     reason     when is_stl is false but SPELLING LOOKS like an STL type that is
%                out of scope (nested container, std::map, a non-arithmetic
%                element, a mutable reference), a human-readable why; '' otherwise.
%
%   Supported: std::string and std::vector<T> with T an arithmetic scalar, taken
%   by value or by const reference. Out of scope (reason set): a non-const
%   reference (an out-parameter), std::vector of a non-arithmetic / nested type,
%   and every other std:: container.
function s = ngen_cpp_stl_type(SPELLING)
  s = struct('is_stl', false, 'kind', '', 'elem_cpp', '', 'elem_ngen', '', 'reason', '');
  raw = strtrim(char(SPELLING));
  % Peel a trailing reference; remember whether it was a mutable (non-const) one.
  isRef = false;
  isConstRef = false;
  base = raw;
  if ~isempty(base) && base(end) == '&'
    isRef = true;
    base = strtrim(base(1:end - 1));
    if base(end) == '&'
      base = strtrim(base(1:end - 1)); % an rvalue reference '&&'
    end
  end
  % Peel a leading 'const' / trailing 'const' qualifier.
  hadConst = false;
  base2 = regexprep(base, '^\s*const\s+', '');
  if ~strcmp(base2, base)
    hadConst = true;
  end
  base = strtrim(regexprep(base2, '\s+const\s*$', ''));
  if isRef && hadConst
    isConstRef = true;
  end

  isString = strcmp(base, 'std::string') || ...
    ~isempty(regexp(base, '^std::(__cxx11::)?basic_string<\s*char', 'once'));
  isVector = ~isempty(regexp(base, '^std::vector<', 'once'));

  if ~isString && ~isVector
    return % not an STL type we track: leave is_stl false, reason empty.
  end

  % A mutable (non-const) reference is an out-parameter: out of scope.
  if isRef && ~isConstRef
    s.reason = 'a non-const STL reference (out-parameter) is not supported';
    return
  end

  if isString
    s.is_stl = true;
    s.kind = 'string';
    s.elem_ngen = 'int8';
    return
  end

  % std::vector<INNER[, allocator]> - take INNER up to the first top-level ',' or
  % the matching '>'.
  inner = ngen_vector_inner(base);
  if isempty(inner)
    s.reason = 'could not read the std::vector element type';
    return
  end
  if ~isempty(regexp(inner, '[<>]', 'once'))
    s.reason = ['nested / templated std::vector element (', inner, ') is not supported'];
    return
  end
  m = ngen_map_c_type(ngen_c_tokenize(inner));
  if ~strcmp(m.category, 'scalar')
    s.reason = ['std::vector element type ''', inner, ''' is not an arithmetic scalar'];
    return
  end
  % Bounded to the real numeric element classes: logical (std::vector<bool> is
  % bit-packed) and complex are out of scope for a vector element.
  numericElems = {'double', 'single', 'int8', 'int16', 'int32', 'int64', ...
    'uint8', 'uint16', 'uint32', 'uint64'};
  if ~any(strcmp(m.ngen_type, numericElems))
    s.reason = ['std::vector element type ''', inner, ''' is out of scope (only real numeric elements)'];
    return
  end
  s.is_stl = true;
  s.kind = 'vector';
  s.elem_cpp = inner;
  s.elem_ngen = m.ngen_type;
end
%=============================================================================
% Extract the first template argument of a 'std::vector<...>' spelling (the
% element type), balancing angle brackets and stopping at the first top-level
% comma (the allocator argument).
function inner = ngen_vector_inner(base)
  inner = '';
  lt = strfind(base, '<');
  if isempty(lt)
    return
  end
  start = lt(1) + 1;
  depth = 1;
  buf = '';
  for k = start:numel(base)
    c = base(k);
    if c == '<'
      depth = depth + 1;
      buf = [buf, c];
    elseif c == '>'
      depth = depth - 1;
      if depth == 0
        break
      end
      buf = [buf, c];
    elseif c == ',' && depth == 1
      break % top-level comma: the allocator argument starts here.
    else
      buf = [buf, c];
    end
  end
  inner = strtrim(buf);
end
%=============================================================================
