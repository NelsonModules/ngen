%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% res = ngen_prototype_to_descriptor(RAW, CTX, DOC)
%   Turn one cleaned C declaration RAW (as produced by ngen_parse_c_header, no
%   trailing ';') into a DRAFT ngen FUNCTIONS descriptor, applying the C -> TYPE
%   table (ngen_map_c_type) and the MODE inference heuristic. CTX is a struct
%   with fields module_name, namespace, language ('c') and, optionally, typedefs
%   (a struct array {NAME, TOKENS} of resolved simple typedefs) and defines (a
%   struct array {NAME, VALUE} of object-like #define integer constants). DOC is
%   the parsed doc-comment struct that preceded RAW (from ngen_parse_doc_comment)
%   or [] when the prototype was undocumented.
%
%   When DOC provides a parameter direction (@param[in|out|in,out]), it sets that
%   VARIABLE's MODE CONFIDENTLY (no TODO), overriding the pointer/const
%   heuristic. @param / @brief / @return descriptions are captured onto per-
%   VARIABLE DESCRIPTION fields and function-level DESCRIPTION / RETURN_DESCRIPTION.
%
%   res has fields:
%     status      'ok'     -> res.descriptor is a valid FUNCTIONS element
%                 'stub'    -> non-goal prototype; res.reason explains why
%                 'ignore'  -> not a function declaration (kept out of the draft)
%     descriptor  the FUNCTIONS element (status 'ok')
%     signature   the raw signature (echoed for stubs / reports)
%     reason      the stub reason (status 'stub')
%     name        the C function name when known
%
%   A DRAFT descriptor carries a TODO channel: a per-VARIABLE TODO cellstr and a
%   function-level TODO banner flagging every inferred MODE, ambiguous TYPE and
%   unresolved DIMENSION. A fully documented prototype (every ambiguous MODE
%   resolved by a @param direction, no other TODO) is emitted CLEAN, with no
%   banner. An undocumented prototype keeps the historical banner unchanged.
function res = ngen_prototype_to_descriptor(RAW, CTX, DOC)
  if nargin < 3
    DOC = [];
  end
  CTX = ngen_ctx_defaults(CTX);
  res = struct('status', 'ignore', 'descriptor', [], 'signature', strtrim(RAW), ...
    'reason', '', 'name', '');
  raw = strtrim(RAW);
  if isempty(raw)
    return
  end

  lead = ngen_first_word(raw);

  % --- typedef: simple ones are consumed by the caller's typedef pass (ignored
  %     here so they add no stub noise); complex ones stay non-goal stubs. -----
  if strcmp(lead, 'typedef')
    if ngen_typedef_is_simple(raw)
      res.status = 'ignore';
      return
    end
    % An opaque-handle typedef of an incomplete struct/union (no body, no
    % function-pointer declarator) is now UNDERSTOOD: it declares an opaque
    % handle type (bound through the synthesized typemap), so it is consumed, not
    % stubbed.
    if ngen_typedef_is_opaque_handle(raw)
      res.status = 'ignore';
      return
    end
    res.status = 'stub';
    if ~isempty(regexp(raw, '\(\s*\*', 'once'))
      res.reason = 'function-pointer typedef (non-goal; needs a hand-written wrapper)';
    else
      res.reason = 'typedef declaration (non-goal; only stdint/stdbool and simple aliases are understood)';
    end
    return
  end
  if any(raw == '{') || any(raw == '}')
    res.status = 'stub';
    res.reason = 'struct/union/enum body or block (non-goal)';
    return
  end

  % --- Locate the (first) top-level parameter parenthesis. -------------------
  [p1, p2, found] = ngen_find_call_parens(raw);
  if ~found
    % No call parentheses: a tag forward-decl or a global variable declaration.
    if any(strcmp(lead, {'struct', 'union'}))
      % A bare 'struct Ctx;' / 'union U;' forward declaration is not a function;
      % it declares an opaque handle type (bound through the synthesized
      % typemap), so it is consumed rather than stubbed.
      if ~isempty(regexp(raw, '^(struct|union)\s+[A-Za-z_]\w*$', 'once'))
        res.status = 'ignore';
      else
        res.status = 'stub';
        res.reason = [lead, ' declaration (non-goal)'];
      end
    elseif strcmp(lead, 'enum')
      res.status = 'stub';
      res.reason = [lead, ' declaration (non-goal)'];
    else
      res.status = 'ignore';
    end
    return
  end

  pre = strtrim(raw(1:p1 - 1));
  params = strtrim(raw(p1 + 1:p2 - 1));
  post = strtrim(raw(p2 + 1:end));
  if ~isempty(post)
    res.status = 'stub';
    res.reason = 'nested/complex declarator or function-pointer parameter (non-goal)';
    return
  end
  if ~isempty(strfind(params, '...'))
    res.status = 'stub';
    res.reason = 'variadic function (non-goal)';
    return
  end

  % --- Return type + function name from the "pre" segment. -------------------
  pretok = ngen_c_tokenize(pre);
  banner_todos = {};
  [pretok, dropped] = ngen_drop_leading_macros(pretok);
  for k = 1:numel(dropped)
    banner_todos{end + 1} = dropped{k};
  end
  if isempty(pretok)
    res.status = 'stub';
    res.reason = 'unable to identify return type and function name';
    return
  end
  name = pretok{end};
  if isempty(regexp(name, '^[A-Za-z_][A-Za-z0-9_]*$', 'once')) || ngen_looks_like_type_word(name)
    res.status = 'stub';
    res.reason = 'unable to identify function name';
    return
  end
  res.name = name;
  % Precedence: user typemap (raw spelling) > resolved typedef > transparent
  % struct registry > built-in table.
  rawret = pretok(1:end - 1);
  retStruct = [];
  retmap = ngen_typemap_lookup_tokens(rawret, CTX.typemap);
  if isempty(retmap)
    rettok = ngen_resolve_typedef_tokens(rawret, CTX.typedefs);
    retmap = ngen_typemap_lookup_tokens(rettok, CTX.typemap);
    if isempty(retmap)
      % A struct RETURNED BY VALUE binds to an output Nelson struct. A struct
      % returned through a pointer is out of scope (falls through to the table,
      % which stubs it).
      sm = ngen_struct_registry_lookup(rettok, CTX.structs);
      if sm.matched && sm.ok && sm.pointer == 0
        retStruct = sm;
        retmap = struct('category', 'struct', 'ngen_type', 'struct', ...
          'is_const', false, 'pointer', 0, 'todos', {{}}, 'reason', '');
      else
        retmap = ngen_map_c_type(rettok);
      end
    end
  end
  if strcmp(retmap.category, 'unsupported')
    res.status = 'stub';
    res.reason = ['return type not supported: ', retmap.reason];
    return
  end

  % --- Build the VARIABLES from the parameter list. --------------------------
  variables = ngen_empty_variable_array();
  isSizeDriver = logical([]);
  isArrayVar = logical([]);
  paramItems = ngen_split_top_level_commas(params);
  usedNames = {};
  argIdx = 0;
  for k = 1:numel(paramItems)
    item = strtrim(paramItems{k});
    if isempty(item)
      continue;
    end
    if any(item == '(') || any(item == ')')
      % A parenthesis inside a single parameter means a function-pointer or
      % other nested declarator: out of scope. Name the offending parameter.
      res.status = 'stub';
      res.reason = ngen_callback_reason(item);
      return
    end
    sp = ngen_split_param(item);
    % Precedence: user typemap (raw spelling) > resolved typedef > transparent
    % struct registry > built-in table.
    pm = ngen_typemap_lookup_tokens(sp.type_tokens, CTX.typemap);
    if isempty(pm)
      typeTokens = ngen_resolve_typedef_tokens(sp.type_tokens, CTX.typedefs);
      pm = ngen_typemap_lookup_tokens(typeTokens, CTX.typemap);
      if isempty(pm)
        % Transparent struct: a DEFINED struct of flat scalar fields (const
        % pointer / pointer / by value) binds field-by-field to a Nelson struct.
        sm = ngen_struct_registry_lookup(typeTokens, CTX.structs);
        if sm.matched
          if ~sm.ok
            res.status = 'stub';
            res.reason = ['parameter type not supported: ', sm.reason];
            return
          end
          argIdx = argIdx + 1;
          v = ngen_new_struct_variable(sm, sp.name, argIdx, usedNames, DOC);
          usedNames{end + 1} = v.NAME;
          variables = ngen_append_variable(variables, v);
          isSizeDriver(end + 1) = false;
          isArrayVar(end + 1) = false;
          continue
        end
        pm = ngen_map_c_type(typeTokens);
      end
    end
    if strcmp(pm.category, 'void')
      if numel(paramItems) == 1 && isempty(sp.name)
        % (void) -> no arguments.
        break;
      end
      res.status = 'stub';
      res.reason = 'void used as a parameter type';
      return
    end
    if strcmp(pm.category, 'unsupported')
      res.status = 'stub';
      res.reason = ['parameter type not supported: ', pm.reason];
      return
    end
    argIdx = argIdx + 1;
    v = ngen_new_variable();
    [vname, nameTodo] = ngen_param_name(sp.name, argIdx, usedNames);
    usedNames{end + 1} = vname;
    v.NAME = vname;
    v.TYPE = pm.ngen_type;
    todos = pm.todos;
    if ~isempty(nameTodo)
      todos{end + 1} = nameTodo;
    end

    % Doc-driven MODE overrides the heuristic (confident, no MODE TODO).
    docParam = ngen_doc_param(DOC, sp.name);
    if ~isempty(docParam) && ~isempty(docParam.DIR)
      v.MODE = docParam.DIR;
    else
      [v.MODE, modeTodos] = ngen_infer_param_mode(pm, vname);
      for j = 1:numel(modeTodos)
        todos{end + 1} = modeTodos{j};
      end
    end
    if ~isempty(docParam) && ~isempty(docParam.DESC)
      v.DESCRIPTION = docParam.DESC;
    end

    % Fixed array dimension from a [N] declarator or a #define constant. The
    % fallback "not recoverable" TODO is added after array<->size linking so an
    % array carries exactly one dimension TODO.
    if strcmp(pm.category, 'array')
      fixed = ngen_resolve_fixed_dim(sp.bracket_inner, CTX.defines);
      if ~isempty(fixed)
        v.DIMENSION_M = 1;
        v.DIMENSION_N = fixed;
        todos{end + 1} = ['array DIMENSION_N inferred from a fixed [', fixed, '] extent; confirm'];
      end
    end
    v.TODO = todos;
    variables = ngen_append_variable(variables, v);
    isSizeDriver(end + 1) = strcmp(pm.category, 'scalar') && ngen_is_dimension_name(vname);
    isArrayVar(end + 1) = strcmp(pm.category, 'array');
  end

  % --- Inferred dimensions (opt-in). Bind the pointer+length idiom (a const
  %     array immediately followed by a size-driver scalar) so the length becomes
  %     a COUNTOF local (the array's element count), not a separate input. The
  %     consumed size driver and array are removed from the linking heuristic
  %     below, so the historical DRAFT link is bypassed only for the bound pair.
  if CTX.infer_dimensions
    [variables, isArrayVar, isSizeDriver] = ngen_bind_inferred_dims(variables, isArrayVar, isSizeDriver);
  end

  % --- Array <-> size-parameter linking. Fill a DRAFT DIMENSION_N on an array
  %     from an adjacent size/dimension scalar when the array has no fixed
  %     dimension yet (still flagged with a confirm TODO). ---------------------
  variables = ngen_link_array_dims(variables, isArrayVar, isSizeDriver);

  % An array with no fixed / linked dimension keeps the historical
  % "not recoverable" confirm TODO (exactly one dimension TODO per array).
  for k = 1:numel(variables)
    if k <= numel(isArrayVar) && isArrayVar(k) && isempty(variables(k).DIMENSION_N)
      variables(k).TODO{end + 1} = 'confirm array DIMENSION_M / DIMENSION_N (not recoverable from the prototype)';
    end
  end

  % --- Synthesized output variable from a non-void return. -------------------
  if ~strcmp(retmap.category, 'void')
    v = ngen_new_variable();
    [rname] = ngen_param_name([name, '_result'], 0, usedNames);
    usedNames{end + 1} = rname;
    v.NAME = rname;
    v.TYPE = retmap.ngen_type;
    v.MODE = 'output';
    todos = retmap.todos;
    if strcmp(retmap.category, 'struct')
      % A by-value struct return: bind it to an output Nelson struct built
      % field-by-field from the returned C struct.
      v.STRUCT = struct('NAME', retStruct.name, 'KIND', retStruct.kind, 'FIELDS', retStruct.fields, 'PASS', 'value');
    elseif strcmp(retmap.category, 'character')
      todos{end + 1} = 'returned string mapped to character/output; needs manual string marshalling - confirm';
    elseif strcmp(retmap.category, 'array')
      todos{end + 1} = 'returned pointer mapped to <type>_array/output; confirm element count and ownership';
    end
    v.TODO = todos;
    if ~isempty(DOC) && isfield(DOC, 'returnDesc') && ~isempty(DOC.returnDesc)
      v.DESCRIPTION = DOC.returnDesc;
    end
    variables = ngen_append_variable(variables, v);
  end

  % --- Assemble the descriptor. ---------------------------------------------
  d = struct();
  d.NELSON_NAME = name;
  d.NELSON_NAMESPACE = CTX.namespace;
  d.MODULE_NAME = CTX.module_name;
  d.SYMBOL = name;
  d.LANGUAGE = CTX.language;
  % A C header describes an ordinary by-value ABI (scalar params by value, a
  % non-void return captured as the output). Fortran stays by-reference.
  if strcmp(CTX.language, 'fortran')
    d.CALLING = 'byref';
  else
    d.CALLING = 'byval';
  end
  d.VARIABLES = variables;

  % Function-level descriptions from the doc-comment (always-present fields, so
  % every descriptor in the array shares one shape; extra fields are tolerated by
  % ngen_check_struct_function).
  d.DESCRIPTION = '';
  d.RETURN_DESCRIPTION = '';
  if ~isempty(DOC) && isfield(DOC, 'brief') && ~isempty(DOC.brief)
    d.DESCRIPTION = DOC.brief;
  end
  if ~isempty(DOC) && isfield(DOC, 'returnDesc') && ~isempty(DOC.returnDesc)
    d.RETURN_DESCRIPTION = DOC.returnDesc;
  end

  % --- Function-level TODO banner. Kept (unchanged) for an undocumented
  %     prototype; for a documented one it appears only when review items
  %     remain, so a fully documented clean prototype has no banner. ----------
  reviewItems = numel(banner_todos);
  for j = 1:numel(variables)
    reviewItems = reviewItems + numel(variables(j).TODO);
  end
  hasDoc = ngen_doc_is_informative(DOC);
  if reviewItems > 0 || ~hasDoc
    banner = {ngen_draft_banner_line()};
    for k = 1:numel(banner_todos)
      banner{end + 1} = banner_todos{k};
    end
  else
    banner = {};
  end
  d.TODO = banner;
  d.TODO_COUNT = reviewItems;

  res.status = 'ok';
  res.descriptor = d;
end
%=============================================================================
% Fill defaults for optional CTX fields (typedefs / defines) so callers that
% pass only the classic {module_name, namespace, language} struct still work.
function CTX = ngen_ctx_defaults(CTX)
  if ~isfield(CTX, 'typedefs')
    CTX.typedefs = struct('NAME', {}, 'TOKENS', {});
  end
  if ~isfield(CTX, 'defines')
    CTX.defines = struct('NAME', {}, 'VALUE', {});
  end
  if ~isfield(CTX, 'typemap')
    CTX.typemap = struct('KEY', {}, 'VALUE', {});
  end
  if ~isfield(CTX, 'structs')
    % Registry of DEFINED transparent structs (report.structs from the python
    % backend). Empty for the .m backend, so struct binding never fires there and
    % the .m output stays byte-identical.
    CTX.structs = struct('kind', {}, 'name', {}, 'fields', {});
  end
  if ~isfield(CTX, 'infer_dimensions')
    % Opt-in inferred dimensions (pointer+length idiom). Off by default so every
    % existing draft is byte-identical.
    CTX.infer_dimensions = false;
  end
end
%=============================================================================
% Look up the doc @param entry for a declared C parameter name (case-sensitive).
% Returns [] when DOC is empty or the name is absent / unnamed.
function p = ngen_doc_param(DOC, cname)
  p = [];
  if isempty(DOC) || isempty(cname) || ~isfield(DOC, 'params')
    return
  end
  for k = 1:numel(DOC.params)
    if strcmp(DOC.params(k).NAME, cname)
      p = DOC.params(k);
      return
    end
  end
end
%=============================================================================
% True when a doc-comment carries usable intent (a direction, a brief, a return
% description, or any parameter description) - used to decide whether the
% historical DRAFT banner is suppressed for a clean prototype.
function tf = ngen_doc_is_informative(DOC)
  tf = false;
  if isempty(DOC)
    return
  end
  if isfield(DOC, 'brief') && ~isempty(DOC.brief)
    tf = true; return
  end
  if isfield(DOC, 'returnDesc') && ~isempty(DOC.returnDesc)
    tf = true; return
  end
  if isfield(DOC, 'params')
    for k = 1:numel(DOC.params)
      if ~isempty(DOC.params(k).DIR) || ~isempty(DOC.params(k).DESC)
        tf = true; return
      end
    end
  end
end
%=============================================================================
% Classify a 'typedef ...' declaration as a SIMPLE alias we can resolve (base
% type + one name, no braces / parentheses / commas / brackets) vs a complex one
% (struct/union body, function pointer, array) that stays a non-goal stub.
function tf = ngen_typedef_is_simple(raw)
  tf = false;
  if any(raw == '{') || any(raw == '}') || any(raw == '(') || any(raw == ')') ...
      || any(raw == '[') || any(raw == ']') || any(raw == ',')
    return
  end
  toks = ngen_c_tokenize(regexprep(raw, '^typedef\>', ''));
  if numel(toks) < 2
    return
  end
  if any(strcmp(toks, 'struct')) || any(strcmp(toks, 'union')) || any(strcmp(toks, 'enum'))
    return
  end
  last = toks{end};
  tf = ~isempty(regexp(last, '^[A-Za-z_][A-Za-z0-9_]*$', 'once')) && ~ngen_looks_like_type_word(last);
end
%=============================================================================
% Classify a 'typedef ...' declaration as an OPAQUE HANDLE typedef of an
% incomplete struct/union: 'typedef struct Ctx Ctx' or 'typedef struct Ctx
% *CtxHandle'. It must carry no { ... } body (that is a defined, transparent
% record) and no function-pointer declarator (parentheses). Such a typedef is
% understood as declaring an opaque handle type, so it is consumed, not stubbed.
function tf = ngen_typedef_is_opaque_handle(raw)
  tf = false;
  if any(raw == '{') || any(raw == '}') || any(raw == '(') || any(raw == ')') ...
      || any(raw == '[') || any(raw == ']') || any(raw == ',')
    return
  end
  tf = ~isempty(regexp(raw, '^typedef\s+(struct|union)\s+[A-Za-z_]\w*\s+\**\s*[A-Za-z_]\w*$', 'once'));
end
%=============================================================================
% Expand any typedef-name token in TOKENS to its stored base tokens, recursively
% (a bounded number of passes guards against a typedef cycle).
function out = ngen_resolve_typedef_tokens(tokens, typedefs)
  out = tokens;
  if isempty(typedefs)
    return
  end
  for pass = 1:8
    changed = false;
    expanded = {};
    for k = 1:numel(out)
      base = ngen_typedef_lookup(out{k}, typedefs);
      if isempty(base)
        expanded{end + 1} = out{k};
      else
        for j = 1:numel(base)
          expanded{end + 1} = base{j};
        end
        changed = true;
      end
    end
    out = expanded;
    if ~changed
      return
    end
  end
end
%=============================================================================
function base = ngen_typedef_lookup(tok, typedefs)
  base = {};
  for k = 1:numel(typedefs)
    if strcmp(typedefs(k).NAME, tok)
      base = typedefs(k).TOKENS;
      return
    end
  end
end
%=============================================================================
% Resolve a fixed array extent from a declarator's bracket contents: a numeric
% literal (e.g. 'x[3]') or an object-like #define name (e.g. 'x[NDIM]'). Returns
% the extent as a decimal string, or '' when it cannot be resolved.
function s = ngen_resolve_fixed_dim(bracketInner, defines)
  s = '';
  inner = strtrim(bracketInner);
  if isempty(inner)
    return
  end
  if ~isempty(regexp(inner, '^\d+$', 'once'))
    s = inner;
    return
  end
  for k = 1:numel(defines)
    if strcmp(defines(k).NAME, inner)
      s = num2str(defines(k).VALUE);
      return
    end
  end
end
%=============================================================================
% Describe a function-pointer / callback parameter for the stub reason, naming
% the offending parameter when its name can be read from the declarator.
function reason = ngen_callback_reason(item)
  nm = regexp(item, '\(\s*\*\s*([A-Za-z_][A-Za-z0-9_]*)', 'tokens', 'once');
  if ~isempty(nm)
    reason = ['parameter ''', nm{1}, ''' is a function pointer / callback (non-goal); ', ...
      'ngen does not generate callback trampolines, so this function needs a hand-written wrapper'];
  else
    reason = ['function-pointer / callback parameter (non-goal); ngen does not generate ', ...
      'callback trampolines, so this function needs a hand-written wrapper'];
  end
end
%=============================================================================
% Link each array VARIABLE with no dimension yet to an adjacent size/dimension
% scalar (the parameter just after it, else just before it), filling a DRAFT
% 1-D DIMENSION (DIMENSION_M = 1, DIMENSION_N = '<size>') and a confirm TODO.
function variables = ngen_link_array_dims(variables, isArrayVar, isSizeDriver)
  n = numel(variables);
  for k = 1:n
    if k > numel(isArrayVar) || ~isArrayVar(k)
      continue;
    end
    if ~isempty(variables(k).DIMENSION_N)
      continue;  % already fixed (e.g. from a [N] declarator)
    end
    link = 0;
    if k + 1 <= n && k + 1 <= numel(isSizeDriver) && isSizeDriver(k + 1)
      link = k + 1;
    elseif k - 1 >= 1 && isSizeDriver(k - 1)
      link = k - 1;
    end
    if link == 0
      continue;
    end
    variables(k).DIMENSION_M = 1;
    variables(k).DIMENSION_N = variables(link).NAME;
    variables(k).TODO{end + 1} = ['DRAFT DIMENSION_N linked to size parameter ''', ...
      variables(link).NAME, '''; confirm the shape'];
  end
end
%=============================================================================
% Bind the pointer+length idiom as an INFERRED dimension (opt-in). For each array
% VARIABLE with no fixed dimension and an adjacent size-driver scalar (the
% parameter just after it, else just before it), mark the size driver COUNTOF =
% the array NAME (its length becomes the array's element count, a generated local
% - not a Nelson input) and remove BOTH from the draft-linking heuristic (the
% array's isArrayVar and the size driver's isSizeDriver are cleared) so the
% historical DIMENSION_N link is bypassed for the bound pair. Conservative: only
% the unambiguous adjacent const-array + size-driver pattern; every other array
% and every other size driver flow through the unchanged link heuristic.
function [variables, isArrayVar, isSizeDriver] = ngen_bind_inferred_dims(variables, isArrayVar, isSizeDriver)
  n = numel(variables);
  consumed = false(1, n);
  for k = 1:n
    if k > numel(isArrayVar) || ~isArrayVar(k)
      continue;
    end
    if ~isempty(variables(k).DIMENSION_N)
      continue;  % already fixed (e.g. from a [N] declarator)
    end
    link = 0;
    if k + 1 <= n && k + 1 <= numel(isSizeDriver) && isSizeDriver(k + 1) && ~consumed(k + 1)
      link = k + 1;
    elseif k - 1 >= 1 && isSizeDriver(k - 1) && ~consumed(k - 1)
      link = k - 1;
    end
    if link == 0
      continue;
    end
    variables(link).COUNTOF = variables(k).NAME;
    variables(link).TODO{end + 1} = ['DRAFT: bound as the inferred length of ''', ...
      variables(k).NAME, ''' (its element count); confirm'];
    variables(k).TODO{end + 1} = ['DRAFT: length inferred from ''', ...
      variables(link).NAME, ''' (element count); confirm'];
    consumed(k) = true;
    consumed(link) = true;
    isArrayVar(k) = false;      % handled by the inferred length, not the linker
    isSizeDriver(link) = false; % consumed, so it cannot link another array
  end
end
%=============================================================================
% MODE inference for one mapped parameter (see the Phase 3 reference).
function [mode, todos] = ngen_infer_param_mode(pm, vname)
  todos = {};
  switch pm.category
    case 'scalar'
      mode = 'input';
      if ngen_is_dimension_name(vname) || ~isempty(regexp(pm.ngen_type, '^u?int', 'once'))
        if ngen_is_dimension_name(vname)
          todos{end + 1} = ['''', vname, ''' looks like a size/leading-dimension driver; consider MODE local with VALUE (int)X.getDimensions()... and linking it to an array DIMENSION'];
        end
      end
    case 'character'
      mode = 'input';
      if ~pm.is_const
        mode = 'in_out';
        todos{end + 1} = 'non-const char* mapped to character/in_out; confirm string in/out/in_out (or an int8 buffer)';
      end
    case 'array'
      if pm.is_const
        mode = 'input';
      else
        mode = 'in_out';
        todos{end + 1} = 'non-const pointer defaulted to in_out; confirm input / output / in_out';
      end
    otherwise
      mode = 'input';
  end
end
%=============================================================================
% Names that typically drive an array dimension in C numeric APIs.
function tf = ngen_is_dimension_name(name)
  lname = lower(name);
  exact = {'n', 'm', 'k', 'size', 'len', 'length', 'count', 'num', 'nrhs', 'nrow', 'ncol', 'rows', 'cols', 'dim', 'lda'};
  tf = any(strcmp(lname, exact));
  if tf
    return
  end
  prefixes = {'ld', 'inc', 'dim', 'num', 'n_', 'len'};
  for k = 1:numel(prefixes)
    p = prefixes{k};
    if length(lname) > length(p) && strcmp(lname(1:length(p)), p)
      tf = true;
      return
    end
  end
end
%=============================================================================
% Split one parameter into a declared name (or '') and its type tokens. A
% trailing array declarator ([], [N]) is normalized to one extra '*' level; the
% innermost bracket contents (if any) are returned in sp.bracket_inner so a
% fixed extent [N] can be recovered by the caller.
function sp = ngen_split_param(paramStr)
  sp = struct('name', '', 'type_tokens', {{}}, 'bracket_inner', '');
  tokens = ngen_c_tokenize(paramStr);
  if isempty(tokens)
    return
  end
  extraPtr = 0;
  % Peel trailing [ ... ] groups.
  while numel(tokens) >= 2 && strcmp(tokens{end}, ']')
    depth = 0;
    idx = numel(tokens);
    while idx >= 1
      if strcmp(tokens{idx}, ']')
        depth = depth + 1;
      elseif strcmp(tokens{idx}, '[')
        depth = depth - 1;
        if depth == 0
          break;
        end
      end
      idx = idx - 1;
    end
    if idx < 1
      break;
    end
    inner = tokens(idx + 1:end - 1);
    if isempty(sp.bracket_inner) && ~isempty(inner)
      sp.bracket_inner = strtrim(strjoin(inner, ' '));
    end
    tokens = tokens(1:idx - 1);
    extraPtr = extraPtr + 1;
  end
  % A trailing identifier that is not a type keyword is the parameter name.
  if ~isempty(tokens)
    last = tokens{end};
    if ~isempty(regexp(last, '^[A-Za-z_][A-Za-z0-9_]*$', 'once')) && ~ngen_looks_like_type_word(last)
      candidate = tokens(1:end - 1);
      if ~isempty(candidate) && ngen_has_type_specifier(candidate)
        sp.name = last;
        tokens = candidate;
      end
    end
  end
  for k = 1:extraPtr
    tokens{end + 1} = '*';
  end
  sp.type_tokens = tokens;
end
%=============================================================================
% True when a token list contains at least one real type specifier (so we can
% tell "unknown_type name" from "unknown_type" with no name).
function tf = ngen_has_type_specifier(tokens)
  tf = false;
  for k = 1:numel(tokens)
    t = tokens{k};
    if strcmp(t, '*') || strcmp(t, '[') || strcmp(t, ']') || strcmp(t, 'const') || strcmp(t, 'volatile')
      continue;
    end
    if ~isempty(regexp(t, '^\d+$', 'once'))
      continue;
    end
    tf = true;
    return
  end
end
%=============================================================================
% Recognize a fundamental / stdint type spelling (used to reject it as a name).
function tf = ngen_looks_like_type_word(tok)
  words = {'void', 'char', 'short', 'int', 'long', 'float', 'double', ...
    'signed', 'unsigned', 'const', 'volatile', 'struct', 'union', 'enum', ...
    '_Bool', 'bool', '_Complex', '_Fcomplex', '_Dcomplex', ...
    'int8_t', 'int16_t', 'int32_t', 'int64_t', ...
    'uint8_t', 'uint16_t', 'uint32_t', 'uint64_t', ...
    'size_t', 'ssize_t', 'ptrdiff_t', 'intptr_t', 'uintptr_t'};
  tf = any(strcmp(tok, words));
end
%=============================================================================
% Drop leading ALL-CAPS export macros / unknown qualifiers before the return
% type (WINAPI, CALLBACK, NELSON_IMPEXP-like). Returns the cleaned token list
% and cellstr notes. Stops at the first fundamental / lower-case token.
function [tokens, notes] = ngen_drop_leading_macros(tokens)
  notes = {};
  while ~isempty(tokens)
    t = tokens{1};
    if numel(tokens) == 1
      break; % never drop the last token (it is the function name)
    end
    if ~isempty(regexp(t, '^[A-Z][A-Z0-9_]*$', 'once')) && ~ngen_looks_like_type_word(t)
      notes{end + 1} = ['dropped leading unknown macro/qualifier ''', t, ''' before the return type'];
      tokens = tokens(2:end);
    else
      break;
    end
  end
end
%=============================================================================
% Choose a valid, unique variable name. base '' -> synthesize argN + a TODO.
function [vname, todo] = ngen_param_name(base, argIdx, used)
  todo = '';
  if isempty(base)
    vname = ['arg', num2str(argIdx)];
    todo = ['unnamed parameter; synthesized name ''', vname, ''''];
  else
    vname = base;
  end
  if isempty(regexp(vname, '^[A-Za-z_][A-Za-z0-9_]*$', 'once'))
    vname = ['arg', num2str(argIdx)];
  end
  original = vname;
  suffix = 1;
  while any(strcmp(used, vname))
    vname = [original, '_', num2str(suffix)];
    suffix = suffix + 1;
  end
end
%=============================================================================
% First identifier-like word of a declaration.
function w = ngen_first_word(raw)
  w = '';
  m = regexp(raw, '^\s*([A-Za-z_][A-Za-z0-9_]*)', 'tokens', 'once');
  if ~isempty(m)
    w = m{1};
  end
end
%=============================================================================
% Locate the first top-level '(' and its matching ')'.
function [p1, p2, found] = ngen_find_call_parens(raw)
  p1 = 0; p2 = 0; found = false;
  depth = 0;
  for k = 1:length(raw)
    c = raw(k);
    if c == '('
      if depth == 0 && p1 == 0
        p1 = k;
      end
      depth = depth + 1;
    elseif c == ')'
      depth = depth - 1;
      if depth == 0 && p1 > 0
        p2 = k;
        found = true;
        return
      end
    end
  end
end
%=============================================================================
% Split a parameter list on top-level commas (paren/bracket-depth aware).
function items = ngen_split_top_level_commas(params)
  items = {};
  depth = 0;
  buf = blanks(0);
  for k = 1:length(params)
    c = params(k);
    switch c
      case {'(', '[', '{'}
        depth = depth + 1; buf(end + 1) = c;
      case {')', ']', '}'}
        depth = depth - 1; buf(end + 1) = c;
      case ','
        if depth <= 0
          items{end + 1} = buf; buf = blanks(0);
        else
          buf(end + 1) = c;
        end
      otherwise
        buf(end + 1) = c;
    end
  end
  items{end + 1} = buf;
end
%=============================================================================
% A fresh VARIABLE record with the canonical field order. STRUCT carries the
% transparent-struct descriptor for a TYPE 'struct' variable and is [] for every
% other type (present on all so a mixed VARIABLES array stays homogeneous).
function v = ngen_new_variable()
  v = struct('NAME', '', 'TYPE', '', 'MODE', '', 'VALUE', [], ...
    'DIMENSION_M', [], 'DIMENSION_N', [], 'DESCRIPTION', '', 'TODO', {{}}, ...
    'STRUCT', []);
end
%=============================================================================
% Build a transparent-struct VARIABLE from a struct-registry match SM (from
% ngen_struct_registry_lookup): TYPE 'struct' + a STRUCT descriptor (NAME +
% FIELDS + PASS). MODE is inferred: a const pointer or a by-value struct is an
% input; a non-const pointer defaults to in_out (with a confirm TODO), matching
% the array heuristic. A @param direction (DOC) overrides the inference.
function v = ngen_new_struct_variable(sm, cname, argIdx, usedNames, DOC)
  v = ngen_new_variable();
  [vname, nameTodo] = ngen_param_name(cname, argIdx, usedNames);
  v.NAME = vname;
  v.TYPE = 'struct';
  todos = {};
  if ~isempty(nameTodo)
    todos{end + 1} = nameTodo;
  end
  if sm.pointer == 0
    pass = 'value';
  else
    pass = 'pointer';
  end
  v.STRUCT = struct('NAME', sm.name, 'KIND', sm.kind, 'FIELDS', sm.fields, 'PASS', pass);
  docParam = ngen_doc_param(DOC, cname);
  if ~isempty(docParam) && ~isempty(docParam.DIR)
    v.MODE = docParam.DIR;
  elseif sm.pointer == 0 || sm.is_const
    v.MODE = 'input';
  else
    v.MODE = 'in_out';
    todos{end + 1} = 'non-const struct pointer defaulted to in_out; confirm input / output / in_out';
  end
  if ~isempty(docParam) && ~isempty(docParam.DESC)
    v.DESCRIPTION = docParam.DESC;
  end
  v.TODO = todos;
end
%=============================================================================
function a = ngen_empty_variable_array()
  a = ngen_new_variable();
  a(1) = [];
end
%=============================================================================
function arr = ngen_append_variable(arr, v)
  arr(end + 1) = v;
end
%=============================================================================
