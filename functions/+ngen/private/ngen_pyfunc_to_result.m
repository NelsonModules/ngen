%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% res = ngen_pyfunc_to_result(PYFUNC, CTX, DOC, PYTYPEDEFS)
%   Turn one pycparser-parsed function PYFUNC (from ngen_pycparse.py: a struct
%   with NAME, RET {base,ptr,const,kind} and PARAMS[{name,type{...}}]) into the
%   same 'res' structure ngen_prototype_to_descriptor returns, so the python
%   backend feeds the exact same downstream contract as the .m parser (typemap,
%   typedef precedence, dim linking, Doxygen merge, MODE inference, stubs, banner).
%
%   The fidelity gain lives in the RECONSTRUCTION: pycparser resolved the true
%   structure (pointee-const vs pointer-const, precise indirection level, the
%   typedef-resolved base, function-pointer classification) with a real C parser,
%   so this emits an UNAMBIGUOUS normalized prototype the .m assembler can trust -
%   e.g. 'double * const x' (a const pointer to mutable data) is emitted as
%   'double * x' and correctly becomes MODE in_out, whereas the .m front end sees
%   the bare 'const' token and mis-classifies it as input.
%
%   Function-pointer and variadic parameters (and a function-pointer return),
%   which cannot be reconstructed into a bindable prototype, are turned into a
%   precise stub naming the offending parameter (ngen has no opaque-pointer TYPE).
%   Everything else - including struct-by-value / struct-pointer and T** - is
%   reconstructed and left to ngen_prototype_to_descriptor to bind or stub exactly
%   as it would a hand-written prototype (so a user Typemap still applies on top).
function res = ngen_pyfunc_to_result(PYFUNC, CTX, DOC, PYTYPEDEFS)
  if nargin < 4
    PYTYPEDEFS = struct();
  end
  name = char(PYFUNC.name);
  res = struct('status', 'ignore', 'descriptor', [], 'signature', name, ...
    'reason', '', 'name', name);
  ret = PYFUNC.ret;
  params = ngen_cellify(PYFUNC.params);

  % --- A function-pointer return has no ngen binding. ------------------------
  if ngen_is_funcptr(ret, PYTYPEDEFS)
    res.status = 'stub';
    res.signature = [ngen_typestr(ret), ' ', name, '(...)'];
    res.reason = ['returns a function pointer (non-goal); ngen does not generate ', ...
      'callback trampolines, so this function needs a hand-written wrapper'];
    return
  end

  % --- Function-pointer / variadic parameters: precise, named stubs. ---------
  for k = 1:numel(params)
    p = params{k};
    if ngen_is_variadic(p.type)
      res.status = 'stub';
      res.signature = ngen_reconstruct(ret, name, params);
      res.reason = 'variadic function (non-goal)';
      return
    end
    if ngen_is_funcptr(p.type, PYTYPEDEFS)
      res.status = 'stub';
      res.signature = ngen_reconstruct(ret, name, params);
      pn = char(p.name);
      if isempty(pn)
        pn = ['arg', num2str(k)];
      end
      res.reason = ['parameter ''', pn, ''' is a function pointer / callback (non-goal); ', ...
        'ngen does not generate callback trampolines, so this function needs a hand-written wrapper'];
      return
    end
  end

  % --- Reconstruct a normalized, unambiguous prototype and reuse the .m
  %     descriptor assembler (typemap / typedef / dims / doc / mode / stub). ---
  proto = ngen_reconstruct(ret, name, params);
  res = ngen_prototype_to_descriptor(proto, CTX, DOC);
  if isempty(res.name)
    res.name = name;
  end
end
%=============================================================================
% Emit the C spelling of a {base, ptr, const, kind} type: a leading 'const' only
% when the value / pointee is const (pycparser told us precisely), then one ' *'
% per indirection level.
function s = ngen_typestr(t)
  base = char(t.base);
  s = base;
  if isfield(t, 'const') && ngen_truthy(t.const)
    s = ['const ', base];
  end
  n = 0;
  if isfield(t, 'ptr')
    n = double(t.ptr);
  end
  for k = 1:n
    s = [s, ' *'];
  end
end
%=============================================================================
% Reconstruct 'RET name(p1, p2, ...)' from the parsed pieces. An empty parameter
% list becomes '(void)'.
function proto = ngen_reconstruct(ret, name, params)
  paramStrs = {};
  for k = 1:numel(params)
    p = params{k};
    ps = ngen_typestr(p.type);
    pn = char(p.name);
    if ~isempty(pn)
      ps = [ps, ' ', pn];
    end
    paramStrs{end + 1} = ps;
  end
  if isempty(paramStrs)
    inner = 'void';
  else
    inner = strjoin(paramStrs, ', ');
  end
  proto = [ngen_typestr(ret), ' ', char(name), '(', inner, ')'];
end
%=============================================================================
% True when a type is a function pointer - directly (pycparser kind 'funcptr') or
% through a typedef whose target is a function pointer.
function tf = ngen_is_funcptr(t, pytypedefs)
  tf = false;
  if isfield(t, 'kind') && strcmp(char(t.kind), 'funcptr')
    tf = true;
    return
  end
  if isfield(t, 'kind') && strcmp(char(t.kind), 'plain') && ~isempty(pytypedefs)
    base = char(t.base);
    if isvarname(base) && isfield(pytypedefs, base)
      td = pytypedefs.(base);
      if isfield(td, 'kind') && strcmp(char(td.kind), 'funcptr')
        tf = true;
      end
    end
  end
end
%=============================================================================
function tf = ngen_is_variadic(t)
  tf = isfield(t, 'kind') && strcmp(char(t.kind), 'variadic');
end
%=============================================================================
function tf = ngen_truthy(v)
  if islogical(v)
    tf = any(v(:));
  elseif isnumeric(v)
    tf = any(v(:) ~= 0);
  else
    tf = ~isempty(v);
  end
end
%=============================================================================
% Normalize a jsondecode result (struct array / scalar struct / [] ) into a cell
% array of scalar structs.
function c = ngen_cellify(x)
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
