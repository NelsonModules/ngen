%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% descriptors = ngen.fromheader(HEADERPATH)
% descriptors = ngen.fromheader(HEADERPATH, 'Module', NAME)
% descriptors = ngen.fromheader(HEADERPATH, 'Namespace', NAME)
% descriptors = ngen.fromheader(HEADERPATH, 'Output', 'draft.json')
% [descriptors, report] = ngen.fromheader(...)
%   Generate a DRAFT ngen FUNCTIONS descriptor array from a C header, using the
%   lightweight pure-.m prototype parser (no external dependency, no toolchain).
%
%   HEADERPATH may be a single header file (the classic form), a cellstr / string
%   array of header files, or a directory (every *.h in it is parsed); the
%   descriptors of every header are concatenated.
%
%   A C header does not encode input/output intent (a 'double* x' may be an
%   input, an output, or in-out) nor array dimensions, so the result is a DRAFT:
%   every descriptor carries a TODO channel (a top-level TODO banner and a
%   per-VARIABLE TODO cellstr) flagging every inferred MODE, ambiguous TYPE and
%   unresolved DIMENSION. The user MUST confirm MODE and DIMENSION_* before
%   feeding the descriptor to ngen.gateway.
%
%   Doxygen-aware. A doc-comment (/** */, /*! */ or a run of /// // ! lines)
%   immediately preceding a prototype is parsed: @param[in]/@param[out]/
%   @param[in,out] set that VARIABLE's MODE CONFIDENTLY (no TODO), overriding the
%   pointer heuristic, and @brief / @param / @return descriptions are captured
%   onto DESCRIPTION fields (used by ngen.gateway 'EmitHelp'). A fully documented
%   prototype is emitted CLEAN (no banner, no per-VARIABLE TODO).
%
%   Name-value options:
%     'Module'      (char)  MODULE_NAME for every function (default: derived from
%                           the header basename / directory name).
%     'Namespace'   (char)  NELSON_NAMESPACE for every function (default: '').
%     'Language'    (char)  'c' (default and only supported value for now).
%     'Output'      (char)  when given, also write the draft to this .json path
%                           and a companion '<basename>.todo.md'.
%     'Include'     (char)  a regexp; bind only functions whose C name matches.
%     'Exclude'     (char)  a regexp; skip functions whose C name matches.
%     'StripPrefix' (char)  drop this leading prefix from NELSON_NAME (SYMBOL
%                           keeps the full C name).
%     'Typemap'     (struct | char)  a user type-name -> ngen TYPE registry (a
%                           struct, or a path to a JSON object). It maps a C base-
%                           type spelling (a library alias such as 'real_t', a
%                           platform type such as 'size_t', or a struct/opaque
%                           name) to an ngen TYPE ('double', 'int64',
%                           'double_array', ...) or a marker 'opaque' / 'skip'.
%                           Precedence: user typemap > resolved typedef > built-in
%                           table. With no Typemap the mapping is unchanged.
%     'Backend'     (char)  the C-parsing backend: 'm' (default) is the pure-.m
%                           prototype parser (no dependency, no toolchain; every
%                           existing result is byte-identical). 'python' forces the
%                           optional full-fidelity pycparser backend (a real C
%                           parser: typedefs, structs, function pointers, and
%                           accurate const/pointer levels) after a preflight that
%                           auto-provisions Python + pycparser; 'auto' uses the
%                           python backend when the preflight passes and otherwise
%                           falls back to the .m parser. In every case, if the
%                           python chain is unavailable or pycparser cannot parse
%                           the header, the .m parser is used and the reason is
%                           reported (report.backend / report.backendMessages). The
%                           python backend keeps ngen pure-.m: it only orchestrates
%                           Python via python_engine and reads back JSON.
%     'AutoInstall' (logical, default true)  allow the preflight to run
%                           'pip install pycparser' into the configured Python when
%                           the package is missing; set false to forbid that side
%                           effect (then a missing pycparser falls back to .m).
%     'InferDimensions' (logical, default false)  bind the pointer+length idiom
%                           (a const array parameter immediately followed by a
%                           size-driver scalar, e.g. f(const double* x, int n))
%                           as an INFERRED dimension: the length parameter becomes
%                           a generated LOCAL (the companion array's element count,
%                           via a COUNTOF binding) instead of a separate Nelson
%                           input, so the builtin takes only the vector and drops
%                           one input. Conservative: applied only to the
%                           unambiguous adjacent const-array + size-driver pattern
%                           (1-D length from one companion array); otherwise the
%                           historical DRAFT link (DIMENSION_N = the size
%                           parameter, which stays an input) is kept unchanged.
%                           Off by default, so every existing draft is
%                           byte-identical.
%     'Directives'  (struct | char)  the SWIG '.i' analog: a declarative set (a
%                           struct, or a path to a JSON object) that resolves the
%                           DRAFT ambiguities reproducibly instead of hand-editing
%                           generated C++. Optional blocks: 'rename' (C name ->
%                           NELSON_NAME), 'ignore' (C names to skip), 'mode'
%                           (per-parameter MODE override), 'dimensions' (bind an
%                           array parameter's dims), 'typemap' (inline the same
%                           overrides as 'Typemap'), 'calling' (per-function
%                           'byref'/'byval'), 'namespace' / 'module' (global
%                           overrides). Apply order: parse -> typemap/typedef ->
%                           directives (rename/ignore/mode/dimensions/calling). A
%                           directive that references an unknown function or
%                           parameter is a report warning, never a hard error, so
%                           the file can evolve with the header. Run fromheader
%                           once (draft + TODOs), write a small directives file
%                           resolving them, re-run -> CLEAN descriptors, no TODO.
%
%   Non-goal prototypes (struct/union parameters, function pointers, variadic
%   functions, void*, T**, complex typedefs, ...) are never dropped silently:
%   each is reported as a stub carrying the raw signature and the reason. The
%   optional second output REPORT is a struct with fields:
%     descriptorCount   number of DRAFT descriptors produced
%     stubs             struct array {SIGNATURE, REASON} of stubbed prototypes
%     warnings          cellstr summary of every stub and inferred ambiguity
%     functionCount     number of functions bound (== descriptorCount)
%     cleanCount        functions with 0 TODO (ready as-is)
%     needsReviewCount  functions with >= 1 TODO (confirm before generating)
%     stubCount         number of stubbed prototypes
%     skipped           number of prototypes omitted by Include / Exclude
%     todoCounts        struct array {NELSON_NAME, TODO_COUNT} per function
function [descriptors, report] = fromheader(HEADERPATH, opts)
  arguments
    HEADERPATH {ngen_mustBeHeaderSource}
    opts.Module {ngen_mustBeOptionalName} = ''
    opts.Namespace {ngen_mustBeOptionalName} = ''
    opts.Language {ngen_mustBeCLanguage} = 'c'
    opts.Output {ngen_mustBeTextScalar} = ''
    opts.Include {ngen_mustBeTextScalar} = ''
    opts.Exclude {ngen_mustBeTextScalar} = ''
    opts.StripPrefix {ngen_mustBeTextScalar} = ''
    opts.Typemap {ngen_mustBeTypemapSource} = []
    opts.Directives {ngen_mustBeDirectivesSource} = []
    opts.Backend {ngen_mustBeBackend} = 'm'
    opts.AutoInstall (1,1) {mustBeNumericOrLogical} = true
    opts.InferDimensions (1,1) {mustBeNumericOrLogical} = false
  end
  % --- Directives (the SWIG '.i' analog) + user typemap registry. ------------
  directives = ngen_load_directives(opts.Directives);
  typemapOption = ngen_typemap_to_struct(opts.Typemap);
  % One file can carry everything: merge the Directives 'typemap' block with the
  % explicit 'Typemap' option (the explicit option wins a key clash).
  mergedTypemap = ngen_merge_typemap_structs(directives.typemapStruct, typemapOption);
  userTypemap = ngen_normalize_typemap(mergedTypemap);
  files = ngen_resolve_header_files(HEADERPATH);

  moduleName = char(opts.Module);
  if isempty(moduleName)
    moduleName = ngen_default_module_name(HEADERPATH, files);
  end
  namespace = char(opts.Namespace);
  % Global directive overrides for module / namespace take precedence (the
  % declarative source of truth), so one directives file fully drives the bind.
  if directives.hasModule && ~isempty(directives.module)
    moduleName = directives.module;
  end
  if directives.hasNamespace
    namespace = directives.namespace;
  end
  ctx = struct();
  ctx.module_name = moduleName;
  ctx.namespace = namespace;
  ctx.language = lower(char(opts.Language));
  ctx.typemap = userTypemap;
  % Opt-in: bind the pointer+length idiom (a const array immediately followed by a
  % size-driver scalar) as an INFERRED dimension - the length becomes a generated
  % local (element count of the array), not a Nelson input. Off by default, so the
  % historical draft (the array's DIMENSION_N linked to the size parameter, which
  % stays an input) is byte-identical.
  ctx.infer_dimensions = logical(opts.InferDimensions);

  include = char(opts.Include);
  exclude = char(opts.Exclude);
  stripPrefix = char(opts.StripPrefix);

  % --- Parse every header: gather (decl, doc) pairs and merge the header-wide
  %     typedef and #define maps (a typedef in one header may be used in the
  %     next, so both maps are global before any prototype is interpreted). ----
  allDecls = {};
  allDocs = {};
  ctx.typedefs = struct('NAME', {}, 'TOKENS', {});
  ctx.defines = struct('NAME', {}, 'VALUE', {});
  for f = 1:numel(files)
    [decls, docs, defines] = ngen_parse_c_header(files{f});
    for k = 1:numel(decls)
      allDecls{end + 1} = decls{k};
      allDocs{end + 1} = docs{k};
    end
    ctx.defines = ngen_merge_defines(ctx.defines, defines);
  end
  ctx.typedefs = ngen_collect_typedefs(allDecls);

  % Opaque-handle detection: an incomplete (forward-declared) struct used through
  % a pointer - the 'typedef struct Ctx Ctx;' handle pattern - binds as the
  % opaque uint64 handle TYPE. The synthesized entries feed the SAME typemap path
  % a user 'opaque' marker uses, so BOTH parsing backends bind such a library
  % end to end. They are appended AFTER the user typemap, so a user mapping wins.
  opaqueEntries = ngen_collect_opaque_types(allDecls);
  for k = 1:numel(opaqueEntries)
    ctx.typemap(end + 1) = opaqueEntries(k);
  end

  % --- Choose the parsing backend and produce a list of per-declaration
  %     results (status/descriptor/name/...). The default 'm' backend is the
  %     pure-.m parser (every result byte-identical); 'python'/'auto' use the
  %     optional pycparser backend after a preflight, always falling back to the
  %     .m parser with a reported message when the python chain is unavailable or
  %     pycparser cannot parse the header. -------------------------------------
  backendOpt = lower(char(opts.Backend));
  backendMessages = {};
  usedBackend = 'm';
  pyStructs = ngen_empty_records();
  pyEnums = ngen_empty_enums();
  if strcmp(backendOpt, 'python') || strcmp(backendOpt, 'auto')
    pf = ngen_python_preflight(logical(opts.AutoInstall));
    for k = 1:numel(pf.messages)
      backendMessages{end + 1} = pf.messages{k};
    end
    if pf.ok
      [pyres, pyok, pymsg] = ngen_parse_c_header_python(allDecls);
      backendMessages{end + 1} = pymsg;
      if pyok
        usedBackend = 'python';
        [results, pyStructs, pyEnums] = ngen_python_results(pyres, ctx, allDecls, allDocs);
      else
        backendMessages{end + 1} = 'falling back to the .m parser.';
        results = ngen_m_results(allDecls, allDocs, ctx);
      end
    else
      results = ngen_m_results(allDecls, allDocs, ctx);
    end
  else
    results = ngen_m_results(allDecls, allDocs, ctx);
  end

  descriptors = ngen_empty_descriptor_array();
  stubs = struct('SIGNATURE', {}, 'REASON', {});
  warnings = {};
  stubWarnings = {};
  usedNames = {};
  skipped = 0;
  allCNames = {};
  todoCounts = struct('NELSON_NAME', {}, 'TODO_COUNT', {});
  for k = 1:numel(results)
    res = results{k};
    if ~isempty(res.name)
      allCNames{end + 1} = res.name;
    end
    % Include / Exclude filter on the C function name.
    if ~isempty(res.name) && ~ngen_name_selected(res.name, include, exclude)
      skipped = skipped + 1;
      continue;
    end
    % Directive 'ignore': an explicit skip list (complements Exclude).
    if ~isempty(res.name) && any(strcmp(directives.ignore, res.name))
      skipped = skipped + 1;
      continue;
    end
    switch res.status
      case 'ok'
        d = res.descriptor;
        d.NELSON_NAME = ngen_apply_strip_prefix(d.NELSON_NAME, stripPrefix);
        % Directive 'rename' is more specific than StripPrefix: it names the
        % builtin outright (SYMBOL keeps the C name).
        if isfield(directives.rename, res.name)
          d.NELSON_NAME = char(directives.rename.(res.name));
        end
        d.NELSON_NAME = ngen_unique_name(d.NELSON_NAME, usedNames);
        usedNames{end + 1} = d.NELSON_NAME;
        descriptors = ngen_append_descriptor(descriptors, d);
      case 'stub'
        stubs(end + 1).SIGNATURE = res.signature;
        stubs(end).REASON = res.reason;
        stubWarnings{end + 1} = ['[stub] ', res.signature, '  -- ', res.reason];
      case 'ignore'
        % not a function declaration; intentionally not part of the draft.
    end
  end

  % --- Directive post-pass (mode / dimensions / calling), then a report rebuilt
  %     from the FINAL descriptors so directive-resolved TODOs are gone. -------
  [descriptors, directiveInfo] = ngen_apply_directives(descriptors, directives, allCNames);

  for k = 1:numel(descriptors)
    d = descriptors(k);
    todoCounts(end + 1) = struct('NELSON_NAME', d.NELSON_NAME, 'TODO_COUNT', d.TODO_COUNT);
    for j = 1:numel(d.VARIABLES)
      v = d.VARIABLES(j);
      for t = 1:numel(v.TODO)
        warnings{end + 1} = ['[', d.NELSON_NAME, '.', v.NAME, '] ', v.TODO{t}];
      end
    end
  end
  for k = 1:numel(stubWarnings)
    warnings{end + 1} = stubWarnings{k};
  end
  for k = 1:numel(directiveInfo.warnings)
    warnings{end + 1} = directiveInfo.warnings{k};
  end

  report = struct();
  report.descriptorCount = numel(descriptors);
  report.stubs = stubs;
  report.warnings = warnings;
  report.functionCount = numel(descriptors);
  report.stubCount = numel(stubs);
  report.skipped = skipped;
  report.todoCounts = todoCounts;
  report.directives = directiveInfo;
  report.backend = usedBackend;
  report.backendMessages = backendMessages;
  report.structs = pyStructs;
  report.enums = pyEnums;
  cleanCount = 0;
  for k = 1:numel(descriptors)
    if descriptors(k).TODO_COUNT == 0
      cleanCount = cleanCount + 1;
    end
  end
  report.cleanCount = cleanCount;
  report.needsReviewCount = numel(descriptors) - cleanCount;

  ngen_print_summary(files, report);

  outPath = char(opts.Output);
  if ~isempty(outPath)
    ngen_write_draft_json(descriptors, outPath);
    ngen_write_todo_report(descriptors, stubs, files, outPath);
  end
end
%=============================================================================
% Expand HEADERPATH (file / cellstr / directory) into a cellstr of header files.
function files = ngen_resolve_header_files(HEADERPATH)
  if iscellstr(HEADERPATH) || (isstring(HEADERPATH) && ~isscalar(HEADERPATH))
    files = cellstr(HEADERPATH);
    return
  end
  p = char(HEADERPATH);
  if isdir(p)
    entries = dir([p, '/*.h']);
    files = {};
    for k = 1:numel(entries)
      if ~entries(k).isdir
        files{end + 1} = [p, '/', entries(k).name];
      end
    end
    files = sort(files);
    if isempty(files)
      error('ngen:existingFileExpectedNoHHeaderFound', 'no *.h header found in the directory.');
    end
    return
  end
  files = {p};
end
%=============================================================================
% Default MODULE_NAME: from the single header basename, the directory name, or
% the first header basename (multi-file), sanitized to an identifier.
function name = ngen_default_module_name(HEADERPATH, files)
  if (ischar(HEADERPATH) || isStringScalar(HEADERPATH)) && isdir(char(HEADERPATH))
    parts = strsplit(strrep(char(HEADERPATH), '\', '/'), '/');
    parts = parts(~cellfun(@isempty, parts));
    if isempty(parts)
      base = 'module';
    else
      base = parts{end};
    end
  else
    [~, base, ~] = fileparts(files{1});
  end
  name = ngen_sanitize_identifier(base);
end
%=============================================================================
% Merge two #define constant maps (later definitions win, matching C's textual
% redefinition order within a single translation unit).
function out = ngen_merge_defines(a, b)
  out = a;
  for k = 1:numel(b)
    hit = 0;
    for j = 1:numel(out)
      if strcmp(out(j).NAME, b(k).NAME)
        hit = j;
        break;
      end
    end
    if hit > 0
      out(hit).VALUE = b(k).VALUE;
    else
      out(end + 1) = b(k);
    end
  end
end
%=============================================================================
% Collect simple typedef aliases from the declarations into a {NAME, TOKENS}
% map (base type tokens). Complex typedefs (struct/union/function-pointer/array)
% are left alone (they remain non-goal stubs at prototype time).
function map = ngen_collect_typedefs(decls)
  map = struct('NAME', {}, 'TOKENS', {});
  for k = 1:numel(decls)
    raw = strtrim(decls{k});
    m = regexp(raw, '^\s*([A-Za-z_][A-Za-z0-9_]*)', 'tokens', 'once');
    if isempty(m) || ~strcmp(m{1}, 'typedef')
      continue;
    end
    if any(raw == '{') || any(raw == '}') || any(raw == '(') || any(raw == ')') ...
        || any(raw == '[') || any(raw == ']') || any(raw == ',')
      continue;
    end
    toks = ngen_c_tokenize(regexprep(raw, '^typedef\>', ''));
    if numel(toks) < 2
      continue;
    end
    if any(strcmp(toks, 'struct')) || any(strcmp(toks, 'union')) || any(strcmp(toks, 'enum'))
      continue;
    end
    name = toks{end};
    if isempty(regexp(name, '^[A-Za-z_][A-Za-z0-9_]*$', 'once'))
      continue;
    end
    map(end + 1) = struct('NAME', name, 'TOKENS', {toks(1:end - 1)});
  end
end
%=============================================================================
% True when NAME passes the Include (match required, default all) and Exclude
% (match rejected) regexp filters.
function tf = ngen_name_selected(name, include, exclude)
  tf = true;
  if ~isempty(include) && isempty(regexp(name, include, 'once'))
    tf = false;
    return
  end
  if ~isempty(exclude) && ~isempty(regexp(name, exclude, 'once'))
    tf = false;
  end
end
%=============================================================================
% Drop a leading prefix from a NELSON_NAME (SYMBOL keeps the full C name). The
% stripped result must stay a valid identifier, else the full name is kept.
function out = ngen_apply_strip_prefix(name, prefix)
  out = name;
  if isempty(prefix)
    return
  end
  if length(name) > length(prefix) && strcmp(name(1:length(prefix)), prefix)
    candidate = name(length(prefix) + 1:end);
    if ~isempty(regexp(candidate, '^[A-Za-z_][A-Za-z0-9_]*$', 'once'))
      out = candidate;
    end
  end
end
%=============================================================================
function ngen_print_summary(files, report)
  if iscell(files) && numel(files) == 1
    src = files{1};
  elseif iscell(files)
    src = [num2str(numel(files)), ' header(s)'];
  else
    src = files;
  end
  fprintf('ngen.fromheader: %d draft descriptor(s), %d stub(s) from %s\n', ...
    report.descriptorCount, numel(report.stubs), src);
  fprintf('  clean (0 TODO): %d   needs review (>=1 TODO): %d   skipped by filter: %d\n', ...
    report.cleanCount, report.needsReviewCount, report.skipped);
  if isfield(report, 'backend') && strcmp(report.backend, 'python')
    fprintf('  backend: python (pycparser full-fidelity parsing)\n');
  end
  if isfield(report, 'directives')
    di = report.directives;
    if di.resolvedTodoCount > 0 || di.modeOverrides > 0 || di.dimensionOverrides > 0 || di.callingOverrides > 0
      fprintf('  directives: resolved %d TODO(s) (%d mode, %d dimensions, %d calling); %d remain\n', ...
        di.resolvedTodoCount, di.modeOverrides, di.dimensionOverrides, di.callingOverrides, di.remainingTodoCount);
    end
  end
  fprintf('  DRAFT: confirm every MODE and DIMENSION_* before generating.\n');
  for k = 1:numel(report.stubs)
    fprintf('  [stub] %s  -- %s\n', report.stubs(k).SIGNATURE, report.stubs(k).REASON);
  end
end
%=============================================================================
function ngen_write_draft_json(descriptors, outPath)
  if isempty(descriptors)
    txt = '[]';
  else
    txt = jsonencode(descriptors);
  end
  filewrite(outPath, txt, 'unix');
end
%=============================================================================
function ngen_write_todo_report(descriptors, stubs, files, outPath)
  [outDir, outBase, ~] = fileparts(outPath);
  if isempty(outDir)
    mdPath = [outBase, '.todo.md'];
  else
    mdPath = [outDir, '/', outBase, '.todo.md'];
  end
  if iscell(files)
    srcList = strjoin(files, '`, `');
  else
    srcList = files;
  end
  L = {};
  L{end + 1} = ['# ngen.fromheader draft TODO - ', outBase];
  L{end + 1} = '';
  L{end + 1} = ['Source header(s): `', srcList, '`'];
  L{end + 1} = '';
  L{end + 1} = 'This descriptor is a DRAFT. A C header does not encode input/output';
  L{end + 1} = 'intent or array dimensions, so confirm every MODE and DIMENSION_* below';
  L{end + 1} = 'before running `ngen.gateway`.';
  L{end + 1} = '';
  L{end + 1} = '## Draft descriptors';
  L{end + 1} = '';
  for k = 1:numel(descriptors)
    d = descriptors(k);
    if d.TODO_COUNT == 0
      tag = 'CLEAN';
    else
      tag = [num2str(d.TODO_COUNT), ' TODO'];
    end
    L{end + 1} = ['### ', d.NELSON_NAME, ' (symbol `', d.SYMBOL, '`) - ', tag];
    L{end + 1} = '';
    for j = 1:numel(d.VARIABLES)
      v = d.VARIABLES(j);
      L{end + 1} = ['- `', v.NAME, '` : TYPE `', v.TYPE, '`, MODE `', v.MODE, '`'];
      for t = 1:numel(v.TODO)
        L{end + 1} = ['  - TODO: ', v.TODO{t}];
      end
    end
    L{end + 1} = '';
  end
  L{end + 1} = '## Stubbed (non-goal) prototypes';
  L{end + 1} = '';
  if isempty(stubs)
    L{end + 1} = '(none)';
  else
    for k = 1:numel(stubs)
      L{end + 1} = ['- `', stubs(k).SIGNATURE, ';`'];
      L{end + 1} = ['  - TODO: ', stubs(k).REASON, ' (bind by hand or skip)'];
    end
  end
  L{end + 1} = '';
  filewrite(mdPath, strjoin(L, char(10)), 'unix');
end
%=============================================================================
function name = ngen_sanitize_identifier(base)
  name = regexprep(base, '[^A-Za-z0-9_]', '_');
  if isempty(name) || isempty(regexp(name, '^[A-Za-z_]', 'once'))
    name = ['m_', name];
  end
end
%=============================================================================
function name = ngen_unique_name(name, used)
  original = name;
  suffix = 1;
  while any(strcmp(used, name))
    name = [original, '_', num2str(suffix)];
    suffix = suffix + 1;
  end
end
%=============================================================================
function a = ngen_empty_descriptor_array()
  a = struct('NELSON_NAME', {}, 'NELSON_NAMESPACE', {}, 'MODULE_NAME', {}, ...
    'SYMBOL', {}, 'LANGUAGE', {}, 'CALLING', {}, 'VARIABLES', {}, ...
    'DESCRIPTION', {}, 'RETURN_DESCRIPTION', {}, 'TODO', {}, 'TODO_COUNT', {});
end
%=============================================================================
function arr = ngen_append_descriptor(arr, d)
  arr(end + 1) = d;
end
%=============================================================================
% .m backend: one 'res' per declaration, from the pure-.m prototype parser.
function results = ngen_m_results(allDecls, allDocs, ctx)
  results = {};
  for k = 1:numel(allDecls)
    if isempty(allDocs{k})
      doc = [];
    else
      doc = ngen_parse_doc_comment(allDocs{k});
    end
    results{end + 1} = ngen_prototype_to_descriptor(allDecls{k}, ctx, doc);
  end
end
%=============================================================================
% python backend: one 'res' per pycparser-parsed function, plus the captured
% struct/enum declarations (for the coming struct / opaque-handle codegen). The
% Doxygen intent (@param[in/out], descriptions) is merged back from the .m front
% end (pycparser strips comments), matched by C function name.
function [results, recs, enums] = ngen_python_results(pyres, ctx, allDecls, allDocs)
  results = {};
  recs = ngen_records_of(pyres);
  enums = ngen_enums_of(pyres);
  % Expose the DEFINED transparent structs to the descriptor assembler so a
  % 'const Config*' / 'Config*' / by-value / returned struct parameter binds
  % field-by-field instead of stubbing (transparent struct binding).
  ctx.structs = recs;
  pytypedefs = struct();
  if isfield(pyres, 'typedefs') && isstruct(pyres.typedefs)
    pytypedefs = pyres.typedefs;
  end
  docMap = ngen_build_doc_map(allDecls, allDocs, ctx);
  funcs = ngen_functions_of(pyres);
  for k = 1:numel(funcs)
    fn = funcs{k};
    doc = ngen_lookup_doc(docMap, char(fn.name));
    results{end + 1} = ngen_pyfunc_to_result(fn, ctx, doc, pytypedefs);
  end
end
%=============================================================================
% Build a {NAME, DOC} map of the Doxygen doc-comment that preceded each function
% declaration (the .m front end already associated docs with declarations). The
% C function name comes from the shared prototype parser so it matches exactly.
function map = ngen_build_doc_map(allDecls, allDocs, ctx)
  map = struct('NAME', {}, 'DOC', {});
  for k = 1:numel(allDecls)
    if isempty(allDocs{k})
      continue;
    end
    doc = ngen_parse_doc_comment(allDocs{k});
    r = ngen_prototype_to_descriptor(allDecls{k}, ctx, []);
    if ~isempty(r.name)
      map(end + 1) = struct('NAME', r.name, 'DOC', doc);
    end
  end
end
%=============================================================================
function doc = ngen_lookup_doc(map, name)
  doc = [];
  for k = 1:numel(map)
    if strcmp(map(k).NAME, name)
      doc = map(k).DOC;
      return
    end
  end
end
%=============================================================================
% Normalize the pycparser 'functions' payload (jsondecode gives a struct array, a
% scalar struct, or []) into a cell of scalar structs.
function c = ngen_functions_of(pyres)
  c = {};
  if ~isfield(pyres, 'functions')
    return
  end
  x = pyres.functions;
  if isempty(x)
    c = {};
  elseif iscell(x)
    c = x;
  elseif isstruct(x)
    c = num2cell(x);
  else
    c = {x};
  end
end
%=============================================================================
function recs = ngen_records_of(pyres)
  recs = ngen_empty_records();
  if isfield(pyres, 'records') && ~isempty(pyres.records)
    recs = pyres.records;
  end
end
%=============================================================================
function enums = ngen_enums_of(pyres)
  enums = ngen_empty_enums();
  if isfield(pyres, 'enums') && ~isempty(pyres.enums)
    enums = pyres.enums;
  end
end
%=============================================================================
function r = ngen_empty_records()
  r = struct('kind', {}, 'name', {}, 'fields', {});
end
%=============================================================================
function e = ngen_empty_enums()
  e = struct('name', {}, 'constants', {});
end
%=============================================================================
