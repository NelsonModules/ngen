%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% m = ngen_map_c_type(TYPETOKENS)
%   Map a C type-specifier token sequence (no declared name, but including any
%   '*' / '[' ']' declarator punctuation) onto the ngen descriptor TYPE
%   vocabulary. TYPETOKENS is a cellstr as produced by ngen_c_tokenize.
%
%   Returns a struct m with fields:
%     category   'scalar' | 'array' | 'character' | 'void' | 'unsupported'
%     ngen_type  the ngen TYPE token (from ngen_supported_types), or '' for
%                'void' / 'unsupported'
%     is_const   true when the (outermost) type is const-qualified
%     pointer    pointer/array indirection level (0 = by value)
%     todos      cellstr of ambiguity notes the caller must surface
%     reason     when category is 'unsupported', why it cannot be mapped
%
%   The C -> ngen table and the ambiguity rules are documented in the Phase 3
%   design reference. Ambiguous-but-mappable widths (long, unsigned long,
%   size_t, ...) pick a documented default and add a TODO. Genuinely
%   unsupported spellings (void*, T**, struct/union, long double, C++ &,
%   unknown types) are flagged 'unsupported' so the caller can emit a stub.
function m = ngen_map_c_type(TYPETOKENS)
  m = struct('category', 'unsupported', 'ngen_type', '', 'is_const', false, ...
    'pointer', 0, 'todos', {{}}, 'reason', '');
  if ~iscell(TYPETOKENS)
    TYPETOKENS = {};
  end
  todos = {};
  is_const = false;
  pointer = 0;
  spec = {};
  for k = 1:numel(TYPETOKENS)
    tok = TYPETOKENS{k};
    switch tok
      case 'const'
        is_const = true;
      case {'volatile', 'restrict', '__restrict', 'register'}
        % storage/qualifier noise, irrelevant to the mapped TYPE.
      case '*'
        pointer = pointer + 1;
      case {'[', ']'}
        % A trailing array declarator is normalized to '*' by the caller; a bare
        % '[' still counts as one level of indirection.
        if strcmp(tok, '[')
          pointer = pointer + 1;
        end
      case '&'
        m.reason = 'C++ reference type (&) is not supported';
        return
      otherwise
        if ~isempty(regexp(tok, '^\d+$', 'once'))
          % dimension count inside [] - ignored (draft cannot bind it).
        elseif ~isempty(regexp(tok, '^[A-Z][A-Z0-9_]*$', 'once')) && ~ngen_is_type_keyword(tok)
          % Unknown ALL-CAPS macro that survived pre-tokenization (export macro,
          % calling convention alias, ...). Drop with a low-priority note.
          todos{end + 1} = ['dropped unknown qualifier/macro ''', tok, ''''];
        else
          spec{end + 1} = tok;
        end
    end
  end

  if pointer >= 2
    m.reason = 'double (or higher) pointer T** is not supported';
    m.todos = todos;
    return
  end

  [base, base_todos, unsupported, reason, is_plain_char, is_void] = ngen_base_scalar(spec);
  for k = 1:numel(base_todos)
    todos{end + 1} = base_todos{k};
  end

  if unsupported
    m.reason = reason;
    m.todos = todos;
    return
  end

  m.is_const = is_const;
  m.pointer = pointer;

  if is_void
    if pointer == 1
      % void* is an opaque handle: carried across the ABI as the raw pointer and
      % represented on the Nelson side as a uint64 scalar.
      m.category = 'opaque';
      m.ngen_type = 'opaque';
      todos{end + 1} = 'void* bound as an opaque handle (uint64); confirm this is a handle, not a typed buffer';
      m.todos = todos;
      return
    end
    if pointer >= 2
      m.reason = 'void** (or higher) pointer is not supported';
      m.todos = todos;
      return
    end
    m.category = 'void';
    m.ngen_type = '';
    m.todos = todos;
    return
  end

  if pointer == 0
    m.category = 'scalar';
    m.ngen_type = base;
    m.todos = todos;
    return
  end

  % One level of indirection: pointer / array.
  if is_plain_char
    % Plain char* is treated as a string, not an int8 buffer.
    m.category = 'character';
    m.ngen_type = 'character';
    m.todos = todos;
    return
  end
  m.category = 'array';
  m.ngen_type = [base, '_array'];
  m.todos = todos;
end
%=============================================================================
% Resolve the scalar (by-value) ngen base type from a specifier token list.
function [base, todos, unsupported, reason, is_plain_char, is_void] = ngen_base_scalar(spec)
  base = '';
  todos = {};
  unsupported = false;
  reason = '';
  is_plain_char = false;
  is_void = false;

  if isempty(spec)
    unsupported = true;
    reason = 'missing or unrecognized type specifier';
    return
  end

  % A transparent struct/union (a defined record used by value or by pointer) is
  % not yet bound field-by-field; an OPAQUE struct handle (an incomplete struct
  % used through a pointer) is handled earlier by the opaque typemap path.
  if any(strcmp(spec, 'struct')) || any(strcmp(spec, 'union'))
    unsupported = true;
    reason = 'transparent struct/union binding is not supported yet (opaque struct handles are; see the ngen docs)';
    return
  end

  % A single stdint / stdbool / platform typedef token.
  if numel(spec) == 1
    [base, todos, unsupported, reason, ok] = ngen_map_stdint(spec{1});
    if ok
      return
    end
    % not a stdint token: fall through to the fundamental-type resolver.
  end

  % enum X -> int32 draft.
  if any(strcmp(spec, 'enum'))
    base = 'int32';
    todos{end + 1} = 'enum mapped to int32 (draft); confirm the enum underlying type';
    return
  end

  has_unsigned = any(strcmp(spec, 'unsigned'));
  has_signed = any(strcmp(spec, 'signed'));
  n_long = sum(strcmp(spec, 'long'));
  has_short = any(strcmp(spec, 'short'));
  has_char = any(strcmp(spec, 'char'));
  has_double = any(strcmp(spec, 'double'));
  has_float = any(strcmp(spec, 'float'));
  has_bool = any(strcmp(spec, '_Bool')) || any(strcmp(spec, 'bool'));
  has_complex = any(strcmp(spec, '_Complex')) || any(strcmp(spec, '_Fcomplex')) || any(strcmp(spec, '_Dcomplex'));
  has_void = any(strcmp(spec, 'void'));

  if has_void
    is_void = true;
    return
  end
  if has_bool
    base = 'logical';
    return
  end
  if has_complex
    if has_float || any(strcmp(spec, '_Fcomplex'))
      base = 'scomplex';
    else
      base = 'dcomplex';
    end
    return
  end
  if has_double
    if n_long >= 1
      unsupported = true;
      reason = 'long double has no Nelson type';
      return
    end
    base = 'double';
    return
  end
  if has_float
    base = 'single';
    return
  end
  if has_char
    if has_unsigned
      base = 'uint8';
    elseif has_signed
      base = 'int8';
    else
      base = 'int8';
      is_plain_char = true;
    end
    return
  end
  if has_short
    if has_unsigned
      base = 'uint16';
    else
      base = 'int16';
    end
    return
  end
  if n_long >= 2
    if has_unsigned
      base = 'uint64';
    else
      base = 'int64';
    end
    return
  end
  if n_long == 1
    % LLP64 (Windows) vs LP64 (Unix): 32 vs 64 bits. Pick the Windows default.
    if has_unsigned
      base = 'uint32';
      todos{end + 1} = 'unsigned long is platform-width; defaulted to uint32 (LLP64) - confirm (LP64 = uint64)';
    else
      base = 'int32';
      todos{end + 1} = 'long is platform-width; defaulted to int32 (LLP64) - confirm (LP64 = int64)';
    end
    return
  end
  % int / signed / unsigned (with or without an explicit 'int').
  if any(strcmp(spec, 'int')) || has_signed || has_unsigned
    if has_unsigned
      base = 'uint32';
    else
      base = 'int32';
    end
    return
  end

  unsupported = true;
  reason = ['unknown or unsupported type specifier ''', strtrim(strjoin(spec, ' ')), ''''];
end
%=============================================================================
% Map a single typedef token (stdint / stdbool / platform width). ok=false when
% the token is not one of the recognized fixed-set typedefs.
function [base, todos, unsupported, reason, ok] = ngen_map_stdint(tok)
  base = '';
  todos = {};
  unsupported = false;
  reason = '';
  ok = true;
  switch tok
    case 'int8_t'
      base = 'int8';
    case 'int16_t'
      base = 'int16';
    case 'int32_t'
      base = 'int32';
    case 'int64_t'
      base = 'int64';
    case 'uint8_t'
      base = 'uint8';
    case 'uint16_t'
      base = 'uint16';
    case 'uint32_t'
      base = 'uint32';
    case 'uint64_t'
      base = 'uint64';
    case 'bool'
      base = 'logical';
    case {'size_t', 'uintptr_t'}
      base = 'uint64';
      todos{end + 1} = [tok, ' is platform-width; defaulted to uint64 - confirm width'];
    case {'ssize_t', 'ptrdiff_t', 'intptr_t'}
      base = 'int64';
      todos{end + 1} = [tok, ' is platform-width; defaulted to int64 - confirm width'];
    otherwise
      ok = false;
  end
end
%=============================================================================
% True when a token is a fundamental C type keyword (so it is never mistaken for
% an ALL-CAPS export macro or for a parameter name).
function tf = ngen_is_type_keyword(tok)
  keywords = {'void', 'char', 'short', 'int', 'long', 'float', 'double', ...
    'signed', 'unsigned', 'const', 'volatile', 'struct', 'union', 'enum', ...
    '_Bool', 'bool', '_Complex', '_Fcomplex', '_Dcomplex', ...
    'int8_t', 'int16_t', 'int32_t', 'int64_t', ...
    'uint8_t', 'uint16_t', 'uint32_t', 'uint64_t', ...
    'size_t', 'ssize_t', 'ptrdiff_t', 'intptr_t', 'uintptr_t'};
  tf = any(strcmp(tok, keywords));
end
%=============================================================================
