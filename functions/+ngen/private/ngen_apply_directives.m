%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% [descriptors, info] = ngen_apply_directives(descriptors, DIR, allCNames)
%   Apply the declarative post-parse directives (the SWIG '.i' analog) that
%   resolve DRAFT ambiguities without hand-editing generated C++. rename / ignore
%   are handled by the caller during the parse loop (they touch selection and
%   naming); this pass applies mode / dimensions / calling over the already-built
%   descriptors and recomputes each touched descriptor's TODO channel, so a header
%   whose ambiguities are all bound comes out with 0 TODO.
%
%   DIR is the canonical directive struct from ngen_load_directives. allCNames is
%   the cellstr of every C function name the parser saw (bound, stubbed or
%   ignored), used to warn about directives that reference an unknown function or
%   parameter - a warning in the report, never a hard error, so a directives file
%   can evolve alongside the header.
%
%   Match keys are the C names: a function is matched on SYMBOL (unchanged by
%   rename), a parameter on VARIABLE.NAME.
%
%   info fields: resolvedTodoCount, remainingTodoCount, modeOverrides,
%   dimensionOverrides, callingOverrides, warnings (cellstr).
function [descriptors, info] = ngen_apply_directives(descriptors, DIR, allCNames)
  info = struct('resolvedTodoCount', 0, 'remainingTodoCount', 0, ...
    'modeOverrides', 0, 'dimensionOverrides', 0, 'callingOverrides', 0, ...
    'warnings', {{}});
  warnings = {};

  todoBefore = 0;
  for k = 1:numel(descriptors)
    todoBefore = todoBefore + descriptors(k).TODO_COUNT;
  end

  % --- rename / ignore reference checks (application done in the caller). -----
  rf = fieldnames(DIR.rename);
  for k = 1:numel(rf)
    if ~any(strcmp(allCNames, rf{k}))
      warnings{end + 1} = ['[directive rename] unknown C function ''', rf{k}, ''' (no such prototype)'];
    end
  end
  for k = 1:numel(DIR.ignore)
    if ~any(strcmp(allCNames, DIR.ignore{k}))
      warnings{end + 1} = ['[directive ignore] unknown C function ''', DIR.ignore{k}, ''' (no such prototype)'];
    end
  end

  % --- calling override. -----------------------------------------------------
  cf = fieldnames(DIR.calling);
  for k = 1:numel(cf)
    idx = ngen_find_by_symbol(descriptors, cf{k});
    if idx == 0
      warnings{end + 1} = ['[directive calling] unknown C function ''', cf{k}, ''''];
      continue;
    end
    val = char(DIR.calling.(cf{k}));
    if ~strcmp(val, 'byref') && ~strcmp(val, 'byval')
      error('ngen:invalidDirectiveCallingSByrefByval', 'calling for ''%s'' must be ''byref'' or ''byval''.', cf{k});
    end
    descriptors(idx).CALLING = val;
    info.callingOverrides = info.callingOverrides + 1;
  end

  % --- mode override. --------------------------------------------------------
  mf = fieldnames(DIR.mode);
  for k = 1:numel(mf)
    idx = ngen_find_by_symbol(descriptors, mf{k});
    if idx == 0
      warnings{end + 1} = ['[directive mode] unknown C function ''', mf{k}, ''''];
      continue;
    end
    pmap = DIR.mode.(mf{k});
    pf = fieldnames(pmap);
    for j = 1:numel(pf)
      vi = ngen_find_var(descriptors(idx), pf{j});
      if vi == 0
        warnings{end + 1} = ['[directive mode] ', mf{k}, ': unknown parameter ''', pf{j}, ''''];
        continue;
      end
      mode = char(pmap.(pf{j}));
      if ~any(strcmp(mode, {'input', 'output', 'in_out', 'local'}))
        error('ngen:invalidDirectiveModeSSS', 'mode ''%s'' for %s.%s must be input/output/in_out/local.', mode, mf{k}, pf{j});
      end
      descriptors(idx).VARIABLES(vi).MODE = mode;
      descriptors(idx).VARIABLES(vi).TODO = ngen_drop_todos(descriptors(idx).VARIABLES(vi).TODO, 'mode');
      info.modeOverrides = info.modeOverrides + 1;
    end
  end

  % --- dimensions override. --------------------------------------------------
  df = fieldnames(DIR.dimensions);
  for k = 1:numel(df)
    idx = ngen_find_by_symbol(descriptors, df{k});
    if idx == 0
      warnings{end + 1} = ['[directive dimensions] unknown C function ''', df{k}, ''''];
      continue;
    end
    pmap = DIR.dimensions.(df{k});
    pf = fieldnames(pmap);
    for j = 1:numel(pf)
      vi = ngen_find_var(descriptors(idx), pf{j});
      if vi == 0
        warnings{end + 1} = ['[directive dimensions] ', df{k}, ': unknown parameter ''', pf{j}, ''''];
        continue;
      end
      spec = pmap.(pf{j});
      descriptors(idx).VARIABLES = ngen_set_dimensions(descriptors(idx).VARIABLES, vi, spec, df{k}, pf{j});
      descriptors(idx).VARIABLES(vi).TODO = ngen_drop_todos(descriptors(idx).VARIABLES(vi).TODO, 'dimension');
      info.dimensionOverrides = info.dimensionOverrides + 1;
    end
  end

  % --- Recompute the TODO channel of every touched descriptor. A descriptor no
  %     directive touched is left byte-identical. -----------------------------
  touched = ngen_touched_symbols(DIR);
  for k = 1:numel(descriptors)
    if any(strcmp(touched, descriptors(k).SYMBOL))
      descriptors(k) = ngen_recompute_todo(descriptors(k));
    end
  end

  todoAfter = 0;
  for k = 1:numel(descriptors)
    todoAfter = todoAfter + descriptors(k).TODO_COUNT;
  end
  info.remainingTodoCount = todoAfter;
  info.resolvedTodoCount = max(0, todoBefore - todoAfter);
  info.warnings = warnings;
end
%=============================================================================
function idx = ngen_find_by_symbol(descriptors, sym)
  idx = 0;
  for k = 1:numel(descriptors)
    if strcmp(descriptors(k).SYMBOL, sym)
      idx = k;
      return
    end
  end
end
%=============================================================================
function vi = ngen_find_var(d, name)
  vi = 0;
  for k = 1:numel(d.VARIABLES)
    if strcmp(d.VARIABLES(k).NAME, name)
      vi = k;
      return
    end
  end
end
%=============================================================================
% Remove every TODO of a given kind (see ngen_todo_kind) from a TODO cellstr.
function todos = ngen_drop_todos(todos, kind)
  kept = {};
  for k = 1:numel(todos)
    if ~strcmp(ngen_todo_kind(todos{k}), kind)
      kept{end + 1} = todos{k};
    end
  end
  todos = kept;
end
%=============================================================================
% Bind a parameter's dimensions from a directive spec struct. Two forms:
%   {"m": <int|expr>, "n": <int|expr>}      -> the 2-D DIMENSION_M / DIMENSION_N.
%   {"dimensions": [<int|expr>, ...]}       -> the N-D DIMENSIONS list.
function V = ngen_set_dimensions(V, vi, spec, fname, pname)
  if ~isstruct(spec)
    error('ngen:invalidDirectiveDimensionsSSObject', 'dimensions for %s.%s must be an object ({m,n} or {dimensions:[...]}).', fname, pname);
  end
  if isfield(spec, 'dimensions')
    V(vi).DIMENSIONS = ngen_to_dim_cell(spec.dimensions);
    return
  end
  if isfield(spec, 'm') && isfield(spec, 'n')
    V(vi).DIMENSION_M = ngen_dim_entry(spec.m);
    V(vi).DIMENSION_N = ngen_dim_entry(spec.n);
    return
  end
  error('ngen:invalidDirectiveDimensionsSSNeeds', 'dimensions for %s.%s needs {m,n} or {dimensions:[...]}.', fname, pname);
end
%=============================================================================
function e = ngen_dim_entry(v)
  if isnumeric(v) && isscalar(v)
    e = v;
  elseif isStringScalar(v)
    e = char(v);
  elseif ischar(v)
    e = v;
  else
    error('ngen:invalidDirectiveDimensionEntryIntegerExpression', 'a dimension entry must be an integer or an expression string.');
  end
end
%=============================================================================
function c = ngen_to_dim_cell(v)
  c = {};
  if iscell(v)
    for k = 1:numel(v)
      c{end + 1} = ngen_dim_entry(v{k});
    end
  elseif isnumeric(v)
    for k = 1:numel(v)
      c{end + 1} = v(k);
    end
  else
    c{end + 1} = ngen_dim_entry(v);
  end
end
%=============================================================================
% Every C function name any mode/dimensions/calling directive references.
function syms = ngen_touched_symbols(DIR)
  syms = {};
  blocks = {DIR.mode, DIR.dimensions, DIR.calling};
  for b = 1:numel(blocks)
    f = fieldnames(blocks{b});
    for k = 1:numel(f)
      syms{end + 1} = f{k};
    end
  end
end
%=============================================================================
% Rebuild the function-level DRAFT banner and TODO_COUNT after variable TODOs
% were resolved. Any non-DRAFT banner note (a dropped-macro warning) is kept.
% When nothing remains the descriptor is emitted genuinely CLEAN (no banner).
function d = ngen_recompute_todo(d)
  draftLine = ngen_draft_banner_line();
  extra = {};
  for i = 1:numel(d.TODO)
    if ~strcmp(d.TODO{i}, draftLine)
      extra{end + 1} = d.TODO{i};
    end
  end
  cnt = numel(extra);
  for j = 1:numel(d.VARIABLES)
    cnt = cnt + numel(d.VARIABLES(j).TODO);
  end
  if cnt == 0
    d.TODO = {};
  else
    d.TODO = [{draftLine}, extra];
  end
  d.TODO_COUNT = cnt;
end
%=============================================================================
