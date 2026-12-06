%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% m = ngen_typemap_lookup_tokens(TYPETOKENS, TYPEMAP)
%   Resolve a C type-specifier token list against a user TYPEMAP (a {KEY, VALUE}
%   struct array from ngen_normalize_typemap). When the base spelling of
%   TYPETOKENS matches a typemap KEY, return an m-struct in the exact shape
%   ngen_map_c_type produces (category / ngen_type / is_const / pointer / todos /
%   reason); otherwise return [] so the caller falls back to typedef resolution
%   and the built-in table.
%
%   The base spelling is the concatenation of the type-name tokens with const /
%   volatile qualifiers and pointer/array declarator punctuation stripped; the
%   pointer/array indirection level is applied ON TOP of the mapped base type
%   exactly as the built-in table does (one '*' promotes a scalar TYPE to its
%   '_array' variant, a plain 'character' target stays character). A KEY may be
%   the full spelling (e.g. 'unsigned long' spelled as one token is uncommon, so
%   typical keys are single identifiers such as 'real_t', 'size_t', 'MyHandle');
%   a trailing tag identifier is tried too, so 'struct Foo' also matches key
%   'Foo'.
%
%   A user typemap carries no ambiguity, so the resolved TYPE never adds a TODO.
%   A KEY mapped to the marker 'opaque' resolves to the bindable 'opaque' TYPE
%   (an opaque handle carried as a uint64 scalar), so the enclosing function
%   BINDS - a create/use/free C API is wrapped with no hand-written shim. A KEY
%   mapped to 'skip' still resolves to an 'unsupported' result, so the caller
%   stubs the enclosing function (an explicit, documented opt-out).
function m = ngen_typemap_lookup_tokens(TYPETOKENS, TYPEMAP)
  m = [];
  if isempty(TYPEMAP) || ~iscell(TYPETOKENS) || isempty(TYPETOKENS)
    return
  end
  is_const = false;
  pointer = 0;
  spec = {};
  for k = 1:numel(TYPETOKENS)
    tok = TYPETOKENS{k};
    switch tok
      case 'const'
        is_const = true;
      case {'volatile', 'restrict', '__restrict', 'register'}
        % qualifier noise
      case '*'
        pointer = pointer + 1;
      case '['
        pointer = pointer + 1;
      case ']'
        % nothing
      otherwise
        if isempty(regexp(tok, '^\d+$', 'once'))
          spec{end + 1} = tok;
        end
    end
  end
  if isempty(spec)
    return
  end
  keyFull = strtrim(strjoin(spec, ' '));
  val = ngen_typemap_value(TYPEMAP, keyFull);
  if isempty(val)
    last = spec{end};
    if ~isempty(regexp(last, '^[A-Za-z_][A-Za-z0-9_]*$', 'once')) && ~strcmp(last, keyFull)
      val = ngen_typemap_value(TYPEMAP, last);
    end
  end
  if isempty(val)
    return
  end
  m = ngen_typemap_result(val, pointer, is_const);
end
%=============================================================================
function val = ngen_typemap_value(typemap, key)
  val = '';
  for k = 1:numel(typemap)
    if strcmp(typemap(k).KEY, key)
      val = typemap(k).VALUE;
      return
    end
  end
end
%=============================================================================
% Build the ngen_map_c_type-shaped result from a mapped target VALUE, applying
% the indirection level exactly as the built-in scalar/array/character rules do.
function m = ngen_typemap_result(val, pointer, is_const)
  m = struct('category', 'unsupported', 'ngen_type', '', 'is_const', is_const, ...
    'pointer', pointer, 'todos', {{}}, 'reason', '');
  if strcmp(val, 'opaque')
    % An opaque handle binds at pointer level 0 (a handle typedef such as
    % MyHandle) or 1 (a pointer to an incomplete struct, Foo*); a higher
    % indirection level (Foo**) has no handle binding.
    if pointer >= 2
      m.reason = 'double (or higher) pointer to an opaque type is not supported';
      return
    end
    m.category = 'opaque';
    m.ngen_type = 'opaque';
    return
  end
  if strcmp(val, 'opaque_ptr')
    % An incomplete struct TAG (or a non-pointer typedef of one): it is a handle
    % ONLY through a pointer (Foo*). Passing it by value (struct Foo f) is not a
    % handle - and is not even legal C for an incomplete type - so it stays
    % unsupported and the enclosing function is stubbed.
    if pointer == 1
      m.category = 'opaque';
      m.ngen_type = 'opaque';
      return
    end
    if pointer == 0
      m.reason = 'incomplete struct/union used by value is not an opaque handle (needs a pointer)';
      return
    end
    m.reason = 'double (or higher) pointer to an opaque type is not supported';
    return
  end
  if strcmp(val, 'skip')
    m.reason = 'type mapped to ''skip'' by the user typemap (no ngen binding)';
    return
  end
  if pointer >= 2
    m.reason = 'double (or higher) pointer T** is not supported';
    return
  end
  isArrayVal = length(val) > 6 && strcmp(val(end - 5:end), '_array');
  if strcmp(val, 'character')
    m.category = 'character';
    m.ngen_type = 'character';
    return
  end
  if isArrayVal
    m.category = 'array';
    m.ngen_type = val;
    return
  end
  if pointer == 0
    m.category = 'scalar';
    m.ngen_type = val;
  else
    m.category = 'array';
    m.ngen_type = [val, '_array'];
  end
end
%=============================================================================
