%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% info = ngen_detect_handle_classes(DESCRIPTORS, HEADERFILES, OVERRIDES)
%   Analyze the flat FUNCTIONS DESCRIPTORS produced by ngen.fromheader for an
%   opaque-handle C API (the 'Foo* create(); int use(Foo*); void free(Foo*)'
%   pattern) and group the functions into idiomatic Nelson handle CLASSES.
%
%   A C header does not tell ngen which opaque handle type each 'opaque' TYPE
%   variable refers to (every handle binds to the same uint64 marker), so the
%   handle's C type is recovered by re-scanning the header prototypes
%   (HEADERFILES) with the shared lexer. Each function that touches a handle of
%   type T is classified:
%     constructor : returns a handle of type T and takes no T-handle parameter
%                   (e.g. T_create / T_new / T_open / T_alloc).
%     destructor  : takes a T handle and the C name matches
%                   free/destroy/close/release/delete/dispose (e.g. T_free).
%     method      : takes a T handle (everything else).
%   A function with no opaque handle at all stays FLAT.
%
%   Only a type T that has BOTH a constructor AND at least one method becomes a
%   class; every other function stays flat. A class with a constructor but no
%   destructor still binds (no RAII auto-free) and a warning is recorded.
%
%   OVERRIDES (optional struct) lets a user steer the heuristic:
%     .role.<cfunc>   force a role: 'ctor' | 'method' | 'dtor' | 'flat'
%     .method.<cfunc> force the Nelson method name
%     .class.<key>    rename a class (key = the detected class name or the
%                     canonical handle tag)
%
%   Returns a struct INFO:
%     .classes         cell array of CLASSDESC structs ready for ngen_classdef_emit
%                      (only the qualified constructor+method classes).
%     .classInfos      cell array of friendly per-class report structs
%                      (name, handle_type, constructors, methods, destructor).
%     .classification  struct array {cfunc, nelson_name, role, class, member}.
%     .flatFunctions   cellstr of NELSON_NAMEs that stayed flat.
%     .warnings        cellstr diagnostics (e.g. a class with no destructor).
function info = ngen_detect_handle_classes(DESCRIPTORS, HEADERFILES, OVERRIDES)
  if nargin < 3 || isempty(OVERRIDES)
    OVERRIDES = struct();
  end
  info = struct('classes', {{}}, 'classInfos', {{}}, ...
    'classification', ngen_empty_classification(), 'flatFunctions', {{}}, 'warnings', {{}});

  headerFiles = cellstr(HEADERFILES);
  decls = {};
  for f = 1:numel(headerFiles)
    d = ngen_parse_c_header(headerFiles{f});
    decls = [decls, d];
  end

  [handleSet, tagMap, nameOfTag] = ngen_oa_handle_types(decls);
  if isempty(handleSet)
    % No opaque handle type at all: nothing becomes a class.
    for k = 1:numel(DESCRIPTORS)
      info.flatFunctions{end + 1} = DESCRIPTORS(k).NELSON_NAME;
    end
    return
  end
  protoMap = ngen_oa_proto_map(decls, handleSet, tagMap);

  % --- Classify every descriptor. --------------------------------------------
  entries = {};  % per-descriptor {D, role, tag, member}
  classKeys = {};
  for k = 1:numel(DESCRIPTORS)
    D = DESCRIPTORS(k);
    cname = D.SYMBOL;
    shape = ngen_oa_func_shape(D);
    proto = ngen_oa_proto_lookup(protoMap, cname);

    retTag = '';
    if shape.has_opaque_out && ~isempty(proto)
      retTag = proto.retTag;
    end
    inTags = {};
    for j = 1:numel(shape.opaque_in_param_idx)
      pidx = shape.opaque_in_param_idx(j);
      t = '';
      if ~isempty(proto) && pidx <= numel(proto.paramTags)
        t = proto.paramTags{pidx};
      end
      inTags{end + 1} = t;
    end

    [role, tag] = ngen_oa_classify(cname, retTag, inTags, OVERRIDES);

    ent = struct('D', D, 'role', role, 'tag', tag, 'shape', shape, 'member', '');
    entries{end + 1} = ent;
    if ~isempty(tag) && ~strcmp(role, 'flat')
      classKeys{end + 1} = tag;
    end
  end
  classKeys = unique(classKeys);

  % --- Build the per-class accumulation. -------------------------------------
  qualified = {};
  for c = 1:numel(classKeys)
    key = classKeys{c};
    className = ngen_oa_class_name(key, nameOfTag, OVERRIDES);

    ctorEnts = {};
    methodEnts = {};
    dtorEnts = {};
    for k = 1:numel(entries)
      e = entries{k};
      if ~strcmp(e.tag, key)
        continue
      end
      switch e.role
        case 'ctor'
          ctorEnts{end + 1} = e;
        case 'method'
          methodEnts{end + 1} = e;
        case 'dtor'
          dtorEnts{end + 1} = e;
      end
    end

    if isempty(ctorEnts) || isempty(methodEnts)
      % Not a class: its functions stay flat (handled below).
      continue
    end
    qualified{end + 1} = struct('key', key, 'name', className, ...
      'ctors', {ctorEnts}, 'methods', {methodEnts}, 'dtors', {dtorEnts});
  end

  % --- Resolve method names (prefix strip + collision fallback) and emit the
  %     CLASSDESC + friendly report per qualified class. ----------------------
  emittedFns = {};
  for c = 1:numel(qualified)
    q = qualified{c};
    [classdesc, classInfo, memberByCFunc, usedFns, warns] = ...
      ngen_oa_build_class(q, OVERRIDES);
    info.classes{end + 1} = classdesc;
    info.classInfos{end + 1} = classInfo;
    for w = 1:numel(warns)
      info.warnings{end + 1} = warns{w};
    end
    for u = 1:numel(usedFns)
      emittedFns{end + 1} = usedFns{u};
    end
    % Attach resolved member names back onto the classification entries.
    for k = 1:numel(entries)
      if isfield(memberByCFunc, ngen_oa_field(entries{k}.D.SYMBOL))
        entries{k}.member = memberByCFunc.(ngen_oa_field(entries{k}.D.SYMBOL));
      end
    end
  end

  % --- Classification report + flat list. ------------------------------------
  for k = 1:numel(entries)
    e = entries{k};
    role = e.role;
    tag = e.tag;
    className = '';
    if ~isempty(tag)
      className = ngen_oa_class_name(tag, nameOfTag, OVERRIDES);
    end
    isEmitted = any(strcmp(emittedFns, e.D.NELSON_NAME));
    if ~isEmitted
      % A handle-touching function whose class did not form stays flat.
      role = 'flat';
      className = '';
    end
    info.classification(end + 1) = struct('cfunc', e.D.SYMBOL, ...
      'nelson_name', e.D.NELSON_NAME, 'role', role, 'class', className, 'member', e.member);
    if ~isEmitted
      info.flatFunctions{end + 1} = e.D.NELSON_NAME;
    end
  end
end
%=============================================================================
% Recover the opaque handle type universe from the header declarations:
%   handleSet   cellstr of every identifier that names an opaque handle type.
%   tagMap      struct spelling -> canonical grouping tag (unifies a pointer
%               typedef with its underlying incomplete struct tag).
%   nameOfTag   struct tag -> preferred class name (a public pointer-typedef
%               spelling when one exists, else the tag itself).
function [handleSet, tagMap, nameOfTag] = ngen_oa_handle_types(decls)
  opaqueEntries = ngen_collect_opaque_types(decls);
  handleSet = {};
  for k = 1:numel(opaqueEntries)
    handleSet{end + 1} = opaqueEntries(k).KEY;
  end
  handleSet = unique(handleSet);

  tagMap = struct();
  nameOfTag = struct();
  for k = 1:numel(decls)
    raw = strtrim(decls{k});
    if isempty(raw) || any(raw == '{') || any(raw == '(')
      continue
    end
    tk = regexp(raw, '^typedef\s+(struct|union)\s+([A-Za-z_]\w*)\s+(\**)\s*([A-Za-z_]\w*)$', 'tokens', 'once');
    if ~isempty(tk)
      tag = tk{2};
      stars = tk{3};
      nm = tk{4};
      tagMap.(ngen_oa_field(tag)) = tag;
      if isempty(stars)
        tagMap.(ngen_oa_field(nm)) = tag;
      else
        tagMap.(ngen_oa_field(nm)) = tag;
        % A pointer typedef is the public handle name for this tag.
        nameOfTag.(ngen_oa_field(tag)) = nm;
      end
      continue
    end
    fk = regexp(raw, '^(struct|union)\s+([A-Za-z_]\w*)$', 'tokens', 'once');
    if ~isempty(fk)
      tagMap.(ngen_oa_field(fk{2})) = fk{2};
    end
  end
end
%=============================================================================
% Map every function prototype to its handle info: retTag (canonical tag of the
% returned handle, '' when the return is not a handle) and paramTags (a cellstr,
% one entry per parameter in order, the canonical tag or '').
function protoMap = ngen_oa_proto_map(decls, handleSet, tagMap)
  protoMap = struct('name', {}, 'retTag', {}, 'paramTags', {});
  for k = 1:numel(decls)
    raw = strtrim(decls{k});
    if isempty(raw) || any(raw == '{')
      continue
    end
    [p1, p2, found] = ngen_oa_find_call_parens(raw);
    if ~found
      continue
    end
    pre = strtrim(raw(1:p1 - 1));
    paramsStr = strtrim(raw(p1 + 1:p2 - 1));
    post = strtrim(raw(p2 + 1:end));
    if ~isempty(post)
      continue
    end
    pretok = ngen_c_tokenize(pre);
    if isempty(pretok)
      continue
    end
    name = pretok{end};
    if isempty(regexp(name, '^[A-Za-z_][A-Za-z0-9_]*$', 'once'))
      continue
    end
    retTag = ngen_oa_type_handle(pretok(1:end - 1), handleSet, tagMap);
    paramTags = {};
    items = ngen_oa_split_commas(paramsStr);
    for j = 1:numel(items)
      item = strtrim(items{j});
      if isempty(item)
        continue
      end
      toks = ngen_c_tokenize(item);
      if numel(toks) == 1 && strcmp(toks{1}, 'void')
        continue % (void) -> no parameters
      end
      paramTags{end + 1} = ngen_oa_type_handle(toks, handleSet, tagMap);
    end
    protoMap(end + 1) = struct('name', name, 'retTag', retTag, 'paramTags', {paramTags});
  end
end
%=============================================================================
function proto = ngen_oa_proto_lookup(protoMap, name)
  proto = [];
  for k = 1:numel(protoMap)
    if strcmp(protoMap(k).name, name)
      proto = protoMap(k);
      return
    end
  end
end
%=============================================================================
% Canonical handle tag of a type-token list, or '' when it names no handle.
function tag = ngen_oa_type_handle(tokens, handleSet, tagMap)
  tag = '';
  for k = 1:numel(tokens)
    t = tokens{k};
    if any(strcmp(handleSet, t))
      fld = ngen_oa_field(t);
      if isfield(tagMap, fld)
        tag = tagMap.(fld);
      else
        tag = t;
      end
      return
    end
  end
end
%=============================================================================
% Shape of a descriptor for classification: which VARIABLES are opaque handles
% and where they sit among the parameters / builtin arguments.
%   opaque_in_param_idx  parameter indices (1-based, in declaration order) of the
%                        opaque input handles.
%   opaque_in_arg_pos    builtin-argument positions of the same handles.
%   has_opaque_out       true when a non-void opaque handle is returned.
%   n_args               number of builtin arguments (input / in_out params).
%   ret_void             true when the function returns void (no output var).
function shape = ngen_oa_func_shape(D)
  vars = D.VARIABLES;
  isOut = false(1, numel(vars));
  for k = 1:numel(vars)
    isOut(k) = strcmp(vars(k).MODE, 'output');
  end
  nParams = numel(vars);
  % The synthesized return output (if any) is the trailing 'output' variable(s);
  % everything before the first output is a declared parameter, in order.
  firstOut = find(isOut, 1);
  if ~isempty(firstOut)
    nParams = firstOut - 1;
  end
  opaqueInParam = [];
  argPos = [];
  argCount = 0;
  for k = 1:nParams
    isArg = any(strcmp(vars(k).MODE, {'input', 'in_out'}));
    if isArg
      argCount = argCount + 1;
    end
    if strcmp(vars(k).TYPE, 'opaque') && isArg
      opaqueInParam(end + 1) = k;
      argPos(end + 1) = argCount;
    end
  end
  hasOpaqueOut = false;
  for k = 1:numel(vars)
    if isOut(k) && strcmp(vars(k).TYPE, 'opaque')
      hasOpaqueOut = true;
      break
    end
  end
  shape = struct('opaque_in_param_idx', opaqueInParam, 'opaque_in_arg_pos', argPos, ...
    'has_opaque_out', hasOpaqueOut, 'n_args', argCount, 'ret_void', ~any(isOut));
end
%=============================================================================
% Structural classification of one function, with OVERRIDES applied.
function [role, tag] = ngen_oa_classify(cname, retTag, inTags, OVERRIDES)
  % Structural role.
  role = 'flat';
  tag = '';
  hasIn = ~isempty(inTags) && ~all(cellfun(@isempty, inTags));
  if ~isempty(retTag) && ~any(strcmp(inTags, retTag))
    role = 'ctor';
    tag = retTag;
  elseif hasIn
    tag = ngen_oa_first_nonempty(inTags);
    if ngen_oa_is_destructor_name(cname, tag)
      role = 'dtor';
    else
      role = 'method';
    end
  end
  % Role override (keyed by the raw C function name).
  if isfield(OVERRIDES, 'role') && isstruct(OVERRIDES.role) && ngen_oa_is_ident(cname) && isfield(OVERRIDES.role, cname)
    forced = lower(char(OVERRIDES.role.(cname)));
    switch forced
      case {'ctor', 'constructor'}
        role = 'ctor';
        if isempty(tag) && ~isempty(retTag), tag = retTag; end
      case 'method'
        role = 'method';
        if isempty(tag), tag = ngen_oa_first_nonempty(inTags); end
      case {'dtor', 'destructor'}
        role = 'dtor';
        if isempty(tag), tag = ngen_oa_first_nonempty(inTags); end
      case {'flat', 'skip', 'none'}
        role = 'flat';
        tag = '';
    end
  end
end
%=============================================================================
% True when the C name reads as a destructor for handle type TAG: the whole
% name, or a T_-prefixed / _T-suffixed part, matches a free/destroy verb.
function tf = ngen_oa_is_destructor_name(cname, tag)
  verbs = {'free', 'destroy', 'close', 'release', 'delete', 'dispose'};
  lname = lower(cname);
  ltag = lower(tag);
  core = lname;
  % Strip a leading 'tag_' or trailing '_tag' so 'ctx_free' / 'free_ctx' both hit.
  if ~isempty(ltag)
    if ngen_oa_starts_with(core, [ltag, '_'])
      core = core(numel(ltag) + 2:end);
    elseif ngen_oa_ends_with(core, ['_', ltag])
      core = core(1:end - numel(ltag) - 1);
    end
  end
  tf = any(strcmp(verbs, core));
  if tf
    return
  end
  % Also accept a verb anywhere as a whole word segment (e.g. 'ctx_free_all').
  segs = strsplit(lname, '_');
  for k = 1:numel(segs)
    if any(strcmp(verbs, segs{k}))
      tf = true;
      return
    end
  end
end
%=============================================================================
% Preferred class name for a canonical tag, honoring a class-name override.
function nm = ngen_oa_class_name(key, nameOfTag, OVERRIDES)
  fld = ngen_oa_field(key);
  if isfield(nameOfTag, fld)
    nm = nameOfTag.(fld);
  else
    nm = key;
  end
  % Override keyed by the raw handle tag or by the default class name.
  if isfield(OVERRIDES, 'class') && isstruct(OVERRIDES.class)
    if ngen_oa_is_ident(key) && isfield(OVERRIDES.class, key)
      nm = char(OVERRIDES.class.(key));
    elseif ngen_oa_is_ident(nm) && isfield(OVERRIDES.class, nm)
      nm = char(OVERRIDES.class.(nm));
    end
  end
end
%=============================================================================
% Build the CLASSDESC (for ngen_classdef_emit) + a friendly report struct for
% one qualified class Q. Resolves method names (strip the class prefix, fall
% back to the full C name on a clash) and computes handle positions.
function [classdesc, classInfo, memberByCFunc, usedFns, warns] = ngen_oa_build_class(Q, OVERRIDES)
  warns = {};
  usedFns = {};
  memberByCFunc = struct();
  className = Q.name;

  % --- Constructors. ---------------------------------------------------------
  ctors = ngen_oa_empty_binding();
  ctorInfos = {};
  nCtor = numel(Q.ctors);
  for k = 1:numel(Q.ctors)
    e = Q.ctors{k};
    callable = ngen_oa_callable(e.D);
    b = struct('builtin', callable, 'member', '', 'nargs', e.shape.n_args, ...
      'overloaded', nCtor > 1, 'ret_void', false, 'handle_pos', 0);
    ctors(end + 1) = b;
    usedFns{end + 1} = e.D.NELSON_NAME;
    ctorInfos{end + 1} = struct('builtin', callable, 'nargs', e.shape.n_args);
  end

  % --- Methods (resolve names, detect collisions). ---------------------------
  reserved = {'delete', 'isvalid_handle', className};
  proposed = {};
  for k = 1:numel(Q.methods)
    e = Q.methods{k};
    proposed{k} = ngen_oa_method_name(e.D.SYMBOL, className, OVERRIDES);
  end
  % Collisions across the proposed short names -> fall back to the full C name.
  finalNames = proposed;
  for k = 1:numel(proposed)
    nm = proposed{k};
    clash = sum(strcmp(proposed, nm)) > 1;
    if clash || any(strcmp(reserved, nm)) || ~ngen_oa_is_ident(nm)
      finalNames{k} = e_symbol(Q.methods{k});
    end
  end
  % A full-name fallback might still clash with 'delete' etc.; last resort keeps
  % the C name which is unique per function.
  nameCount = struct();
  for k = 1:numel(finalNames)
    nm = finalNames{k};
    fld = ngen_oa_field(nm);
    if isfield(nameCount, fld)
      nameCount.(fld) = nameCount.(fld) + 1;
    else
      nameCount.(fld) = 1;
    end
  end

  methods = ngen_oa_empty_binding();
  methodInfos = {};
  for k = 1:numel(Q.methods)
    e = Q.methods{k};
    member = finalNames{k};
    callable = ngen_oa_callable(e.D);
    hp = 1;
    if ~isempty(e.shape.opaque_in_arg_pos)
      hp = e.shape.opaque_in_arg_pos(1);
    end
    overloaded = nameCount.(ngen_oa_field(member)) > 1;
    nargsUser = max(e.shape.n_args - 1, 0);
    b = struct('builtin', callable, 'member', member, 'nargs', nargsUser, ...
      'overloaded', overloaded, 'ret_void', e.shape.ret_void, 'handle_pos', hp);
    methods(end + 1) = b;
    usedFns{end + 1} = e.D.NELSON_NAME;
    memberByCFunc.(ngen_oa_field(e.D.SYMBOL)) = member;
    methodInfos{end + 1} = struct('member', member, 'builtin', callable, ...
      'handle_pos', hp, 'nargs', nargsUser);
  end

  % --- Destructor. -----------------------------------------------------------
  destructor = struct('builtin', '', 'present', false);
  if ~isempty(Q.dtors)
    e = Q.dtors{1};
    destructor = struct('builtin', ngen_oa_callable(e.D), 'present', true);
    usedFns{end + 1} = e.D.NELSON_NAME;
    if numel(Q.dtors) > 1
      warns{end + 1} = ['class ', className, ': multiple destructors detected; using ''', ...
        Q.dtors{1}.D.SYMBOL, ''' for RAII auto-free.'];
    end
  else
    warns{end + 1} = ['class ', className, ': no destructor detected; the object binds ', ...
      'WITHOUT RAII auto-free (clear/delete will not free the native handle).'];
  end

  classdesc = struct();
  classdesc.name = className;
  classdesc.cpp_class = Q.key;
  classdesc.handle_type = Q.key;
  classdesc.constructors = ctors;
  classdesc.methods = methods;
  classdesc.destructor = destructor;
  classdesc.skipped = struct('signature', {}, 'reason', {});

  classInfo = struct();
  classInfo.name = className;
  classInfo.handle_type = Q.key;
  classInfo.constructors = ctorInfos;
  classInfo.methods = methodInfos;
  classInfo.hasDestructor = destructor.present;
  classInfo.destructor = destructor.builtin;
  classInfo.classdefFile = '';
end
%=============================================================================
function nm = ngen_oa_method_name(cname, className, OVERRIDES)
  % Explicit method-name override wins (keyed by the raw C function name).
  if isfield(OVERRIDES, 'method') && isstruct(OVERRIDES.method) && ngen_oa_is_ident(cname) && isfield(OVERRIDES.method, cname)
    nm = char(OVERRIDES.method.(cname));
    return
  end
  nm = cname;
  prefix = [lower(className), '_'];
  if ngen_oa_starts_with(lower(cname), prefix) && numel(cname) > numel(prefix)
    cand = cname(numel(prefix) + 1:end);
    if ngen_oa_is_ident(cand)
      nm = cand;
    end
  end
end
%=============================================================================
function callable = ngen_oa_callable(D)
  ns = '';
  if isfield(D, 'NELSON_NAMESPACE')
    ns = char(D.NELSON_NAMESPACE);
  end
  if isempty(ns)
    callable = D.NELSON_NAME;
  else
    callable = [ns, '.', D.NELSON_NAME];
  end
end
%=============================================================================
function s = e_symbol(e)
  s = e.D.SYMBOL;
end
%=============================================================================
function t = ngen_oa_first_nonempty(c)
  t = '';
  for k = 1:numel(c)
    if ~isempty(c{k})
      t = c{k};
      return
    end
  end
end
%=============================================================================
function f = ngen_oa_field(name)
  f = ['x_', regexprep(char(name), '[^A-Za-z0-9_]', '_')];
end
%=============================================================================
function tf = ngen_oa_is_ident(s)
  tf = ischar(s) && ~isempty(s) && ~isempty(regexp(s, '^[A-Za-z_][A-Za-z0-9_]*$', 'once'));
end
%=============================================================================
function tf = ngen_oa_starts_with(s, p)
  tf = numel(s) >= numel(p) && strcmp(s(1:numel(p)), p);
end
%=============================================================================
function tf = ngen_oa_ends_with(s, p)
  tf = numel(s) >= numel(p) && strcmp(s(end - numel(p) + 1:end), p);
end
%=============================================================================
function [p1, p2, found] = ngen_oa_find_call_parens(raw)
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
function items = ngen_oa_split_commas(params)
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
function a = ngen_oa_empty_binding()
  a = struct('builtin', {}, 'member', {}, 'nargs', {}, 'overloaded', {}, ...
    'ret_void', {}, 'handle_pos', {});
end
%=============================================================================
function a = ngen_empty_classification()
  a = struct('cfunc', {}, 'nelson_name', {}, 'role', {}, 'class', {}, 'member', {});
end
%=============================================================================
