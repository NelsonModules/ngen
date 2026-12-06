%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% entries = ngen_collect_opaque_types(DECLS)
%   Scan the pre-tokenized C declarations DECLS (as produced by
%   ngen_parse_c_header, one whitespace-normalized declaration per entry, no
%   trailing ';') for OPAQUE HANDLE types and return synthetic typemap entries
%   (a {KEY, VALUE} struct array) that bind them to the opaque uint64 handle
%   TYPE. These feed the SAME typemap path a user 'opaque' marker uses, so both
%   parsing backends ('m' and 'python') bind an opaque-handle C API with no
%   hand-written shim. They are appended AFTER the user typemap, so an explicit
%   user mapping always wins.
%
%   An opaque handle is an incomplete (forward-declared) struct/union used
%   through a pointer - the classic 'typedef struct Ctx Ctx;' handle pattern, or
%   a bare 'struct Ctx;' forward declaration. Recognized forms:
%     typedef struct Ctx Ctx;        -> Ctx (tag + name) : VALUE 'opaque_ptr'
%     typedef struct Ctx *CtxHandle; -> CtxHandle        : VALUE 'opaque'
%                                       Ctx (tag)         : VALUE 'opaque_ptr'
%     struct Ctx;   (forward decl)   -> Ctx (tag)         : VALUE 'opaque_ptr'
%
%   VALUE semantics (resolved in ngen_typemap_lookup_tokens):
%     'opaque'     a handle typedef that is ALREADY a pointer; binds at pointer
%                  level 0 (CtxHandle h) or 1 (CtxHandle* h).
%     'opaque_ptr' an incomplete struct TAG or a non-pointer struct typedef;
%                  binds ONLY through a pointer (Ctx* c). A by-value use
%                  (struct Ctx c) stays unsupported and is stubbed, because an
%                  incomplete struct cannot be passed by value.
%
%   A struct/union that is DEFINED anywhere in DECLS (it has a { ... } body) is
%   a transparent record, never an opaque handle, and is excluded.
function entries = ngen_collect_opaque_types(DECLS)
  entries = struct('KEY', {}, 'VALUE', {});
  if ~iscell(DECLS) || isempty(DECLS)
    return
  end
  defined = ngen_defined_record_names(DECLS);

  handleNames = {};   % pointer handle typedefs -> 'opaque'
  tagNames = {};      % incomplete tags / non-pointer struct typedefs -> 'opaque_ptr'

  for k = 1:numel(DECLS)
    raw = strtrim(DECLS{k});
    if isempty(raw) || any(raw == '{') || any(raw == '}') || any(raw == '(')
      % A body, or a function/function-pointer declarator: not an opaque handle
      % type declaration.
      continue
    end
    % typedef struct|union <tag> [*...] <name>
    tk = regexp(raw, '^typedef\s+(struct|union)\s+([A-Za-z_]\w*)\s+(\**)\s*([A-Za-z_]\w*)$', 'tokens', 'once');
    if ~isempty(tk)
      tag = tk{2};
      stars = tk{3};
      name = tk{4};
      tagNames{end + 1} = tag;
      if isempty(stars)
        % typedef aliases the incomplete struct directly: still needs a pointer.
        tagNames{end + 1} = name;
      else
        % typedef is a pointer to the incomplete struct: a ready handle.
        handleNames{end + 1} = name;
      end
      continue
    end
    % Bare forward declaration: struct|union <tag>
    fk = regexp(raw, '^(struct|union)\s+([A-Za-z_]\w*)$', 'tokens', 'once');
    if ~isempty(fk)
      tagNames{end + 1} = fk{2};
      continue
    end
  end

  entries = ngen_opaque_entries(handleNames, 'opaque', defined, entries);
  entries = ngen_opaque_entries(tagNames, 'opaque_ptr', defined, entries);
end
%=============================================================================
% Names of every struct/union that has a { ... } body in DECLS (a defined,
% transparent record), by tag and by typedef name, so they are never mistaken
% for opaque handles.
function names = ngen_defined_record_names(DECLS)
  names = {};
  for k = 1:numel(DECLS)
    raw = strtrim(DECLS{k});
    if ~any(raw == '{')
      continue
    end
    % struct|union <tag> { ... }
    tk = regexp(raw, '(struct|union)\s+([A-Za-z_]\w*)\s*\{', 'tokens');
    for j = 1:numel(tk)
      names{end + 1} = tk{j}{2};
    end
    % typedef ... } <name> [, <name> ...] : trailing typedef name(s) after the body.
    if ~isempty(regexp(raw, '^typedef\b', 'once'))
      tail = regexp(raw, '\}([^{}]*)$', 'tokens', 'once');
      if ~isempty(tail)
        ids = regexp(tail{1}, '[A-Za-z_]\w*', 'match');
        for j = 1:numel(ids)
          names{end + 1} = ids{j};
        end
      end
    end
  end
end
%=============================================================================
% Append {KEY, VALUE} entries for each unique NAME not already present and not a
% defined record. Keeps the first VALUE seen for a name (a ready handle typedef
% wins over the same identifier reused as a tag).
function entries = ngen_opaque_entries(names, value, defined, entries)
  for k = 1:numel(names)
    nm = names{k};
    if isempty(nm) || any(strcmp(defined, nm))
      continue
    end
    if ngen_entry_has_key(entries, nm)
      continue
    end
    entries(end + 1) = struct('KEY', nm, 'VALUE', value);
  end
end
%=============================================================================
function tf = ngen_entry_has_key(entries, key)
  tf = false;
  for k = 1:numel(entries)
    if strcmp(entries(k).KEY, key)
      tf = true;
      return
    end
  end
end
%=============================================================================
