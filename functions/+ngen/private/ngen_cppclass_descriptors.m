%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% [classDesc, gatewayFns, shimSpecs] = ngen_cppclass_descriptors(CLASS, MODULE, NAMESPACE)
%   Turn one parsed C++ class record CLASS (from ngen_parse_cpp_header) into:
%     classDesc   a descriptor of the binding (name, C++ qualified name, the
%                 constructors / methods that were BOUND vs SKIPPED and why, and
%                 whether a destructor delete is generated) - the report the user
%                 reads back.
%     gatewayFns  the FUNCTIONS struct array fed to ngen.gateway: one extern "C"
%                 shim builtin per bound constructor / method / destructor, with
%                 the object handle as an opaque uint64 and scalar args/returns.
%     shimSpecs   the specs ngen_cppclass_shim consumes to emit the extern "C"
%                 .cpp that actually calls new/method/delete.
%
%   A constructor or method with an unsupported parameter or return type (a
%   reference, an STL/std::string type, a by-value class, a template, a pointer,
%   anything not a bound scalar) is SKIPPED with a reason - never a hard failure
%   for the whole class. Overloaded constructors / methods are disambiguated with
%   a numeric suffix on the shim builtin name; the generated classdef dispatches
%   the clean method/constructor by argument count.
function [classDesc, gatewayFns, shimSpecs] = ngen_cppclass_descriptors(CLASS, MODULE, NAMESPACE)
  moduleName = char(MODULE);
  namespace = char(NAMESPACE);
  className = char(CLASS.name);
  cppNamespace = char(CLASS.namespace);
  if isempty(cppNamespace)
    qualified = className;
  else
    qualified = [cppNamespace, '::', className];
  end

  classDesc = struct();
  classDesc.name = className;
  classDesc.cpp_class = qualified;
  classDesc.cpp_namespace = cppNamespace;
  classDesc.module = moduleName;
  classDesc.constructors = ngen_empty_binding();
  classDesc.methods = ngen_empty_binding();
  classDesc.destructor = struct('builtin', '', 'present', false);
  classDesc.skipped = struct('signature', {}, 'reason', {});
  classDesc.bases = {};
  if isfield(CLASS, 'bases')
    classDesc.bases = CLASS.bases;
  end
  % An unsupported base configuration (multiple / virtual / non-public) is
  % reported as a skip: the derived class still binds its own members, but no
  % inherited method is bound.
  if isfield(CLASS, 'base_error') && ~isempty(char(CLASS.base_error))
    classDesc.skipped(end + 1) = struct('signature', [className, ' : base'], ...
      'reason', ['inheritance not bound: ', char(CLASS.base_error)]);
  end

  gatewayFns = ngen_empty_gateway_array();
  shimSpecs = ngen_empty_shim_array();

  % --- Constructors. An empty ctor list means an implicit default constructor;
  %     synthesize a no-arg new(). Overloaded ctors get a numeric suffix. -------
  ctors = CLASS.ctors;
  if isempty(ctors)
    ctors = {struct('params', {ngen_empty_param_json()})};
  end
  nCtor = numel(ctors);
  ctorIdx = 0;
  for k = 1:nCtor
    [params, ok, reason] = ngen_map_params(ctors{k}.params);
    sig = [qualified, '(', ngen_params_signature(ctors{k}.params), ')'];
    if ~ok
      classDesc.skipped(end + 1) = struct('signature', sig, ...
        'reason', ['constructor skipped: ', reason]);
      continue
    end
    ctorIdx = ctorIdx + 1;
    if nCtor > 1
      builtin = [className, '_new_', int2str(k)];
    else
      builtin = [className, '_new'];
    end
    spec = struct('builtin', builtin, 'kind', 'ctor', 'cpp_class', qualified, ...
      'cpp_member', '', 'params', {params}, 'ret_ngen', 'opaque', ...
      'ret_cpp', '', 'const_method', false, 'ret_stl', ngen_empty_ret_stl());
    shimSpecs(end + 1) = spec;
    gatewayFns(end + 1) = ngen_ctor_gateway(builtin, params, moduleName, namespace);
    b = struct('builtin', builtin, 'member', '', 'nargs', numel(params), ...
      'overloaded', nCtor > 1, 'ret_void', false, ...
      'param_classes', {ngen_param_classes(params)}, 'inherited', false, ...
      'arg_list', ngen_marshal_arg_list(params), 'ret_stl', ngen_empty_ret_stl());
    classDesc.constructors(end + 1) = b;
  end

  % --- Methods. Public, non-static, non-operator, scalar/void signature only.
  %     Static methods and operators are already excluded by the parser / here. -
  methods = CLASS.methods;
  nameCounts = ngen_method_name_counts(methods);
  seenIndex = struct();
  for k = 1:numel(methods)
    m = methods{k};
    mname = char(m.name);
    sig = ngen_method_signature(qualified, m);
    if isfield(m, 'operator') && logical(m.operator)
      classDesc.skipped(end + 1) = struct('signature', sig, ...
        'reason', 'operator overloading is not bound (deferred).');
      continue
    end
    [params, pok, preason] = ngen_map_params(m.params);
    [retNgen, retCpp, rok, rreason, retStl] = ngen_map_return(char(m.ret));
    if ~pok
      classDesc.skipped(end + 1) = struct('signature', sig, ...
        'reason', ['method skipped: ', preason]);
      continue
    end
    if ~rok
      classDesc.skipped(end + 1) = struct('signature', sig, ...
        'reason', ['method skipped: ', rreason]);
      continue
    end
    overloaded = nameCounts.(ngen_count_key(mname)) > 1;
    if overloaded
      fld = ngen_count_key(mname);
      if isfield(seenIndex, fld)
        seenIndex.(fld) = seenIndex.(fld) + 1;
      else
        seenIndex.(fld) = 1;
      end
      builtin = [className, '_', mname, '_', int2str(seenIndex.(fld))];
    else
      builtin = [className, '_', mname];
    end
    isVoid = isempty(retNgen);
    spec = struct('builtin', builtin, 'kind', 'method', 'cpp_class', qualified, ...
      'cpp_member', mname, 'params', {params}, 'ret_ngen', retNgen, ...
      'ret_cpp', retCpp, 'const_method', logical(m.const), 'ret_stl', retStl);
    shimSpecs(end + 1) = spec;
    gatewayFns(end + 1) = ngen_method_gateway(builtin, params, retNgen, moduleName, namespace);
    isInherited = isfield(m, 'inherited') && logical(m.inherited);
    b = struct('builtin', builtin, 'member', mname, 'nargs', numel(params), ...
      'overloaded', overloaded, 'ret_void', isVoid, ...
      'param_classes', {ngen_param_classes(params)}, 'inherited', isInherited, ...
      'arg_list', ngen_marshal_arg_list(params), 'ret_stl', retStl);
    classDesc.methods(end + 1) = b;
  end

  % --- Destructor. Generated unless the class declares a non-public one (then
  %     'delete' would not compile). An absent destructor is an implicit public
  %     one, so a delete is generated. -----------------------------------------
  hasDtor = logical(CLASS.has_destructor);
  dtorPublic = logical(CLASS.dtor_public);
  if hasDtor && ~dtorPublic
    classDesc.skipped(end + 1) = struct('signature', ['~', className, '()'], ...
      'reason', 'destructor is not public; no delete generated.');
  else
    builtin = [className, '_delete'];
    spec = struct('builtin', builtin, 'kind', 'dtor', 'cpp_class', qualified, ...
      'cpp_member', '', 'params', {ngen_empty_param_array()}, 'ret_ngen', '', ...
      'ret_cpp', 'void', 'const_method', false, 'ret_stl', ngen_empty_ret_stl());
    shimSpecs(end + 1) = spec;
    gatewayFns(end + 1) = ngen_dtor_gateway(builtin, moduleName, namespace);
    classDesc.destructor = struct('builtin', builtin, 'present', true);
  end
end
%=============================================================================
% Map a JSON param list (each {name, type-spelling}) onto bound scalar params.
% ok=false with a reason on the first unsupported type.
function [params, ok, reason] = ngen_map_params(jsonParams)
  params = ngen_empty_param_array();
  ok = true;
  reason = '';
  list = ngen_param_cell(jsonParams);
  for k = 1:numel(list)
    p = list{k};
    spelling = char(p.type);
    pname = char(ngen_param_name(p, k));
    % A bounded STL container parameter (std::string / std::vector<arith>) is
    % marshalled at the boundary; try it before the scalar path.
    stl = ngen_cpp_stl_type(spelling);
    if stl.is_stl
      params(end + 1) = struct('name', pname, 'cpp_type', spelling, ...
        'ngen_type', ngen_stl_param_ngen_type(stl), 'stl_kind', stl.kind, ...
        'elem_cpp', stl.elem_cpp, 'elem_ngen', stl.elem_ngen);
      continue
    end
    if ~isempty(stl.reason)
      ok = false;
      reason = ['parameter ''', pname, ''' has unsupported type ''', spelling, ''' (', stl.reason, ')'];
      params = ngen_empty_param_array();
      return
    end
    [ngenType, tok, treason] = ngen_cpp_scalar_type(spelling);
    if ~tok
      ok = false;
      reason = ['parameter ''', pname, ''' has unsupported type ''', ...
        spelling, ''' (', treason, ')'];
      params = ngen_empty_param_array();
      return
    end
    params(end + 1) = struct('name', pname, 'cpp_type', spelling, ...
      'ngen_type', ngenType, 'stl_kind', '', 'elem_cpp', '', 'elem_ngen', '');
  end
end
%=============================================================================
% The ngen TYPE a bound STL parameter presents on the Nelson side: 'character'
% for a std::string (a char row-string), the element '_array' for a vector.
function t = ngen_stl_param_ngen_type(stl)
  if strcmp(stl.kind, 'string')
    t = 'character';
  else
    t = [stl.elem_ngen, '_array'];
  end
end
%=============================================================================
% Map a C++ return-type spelling: a bound scalar, void, or a bounded STL
% container returned through an opaque handle (retStl carries its kind/element).
function [retNgen, retCpp, ok, reason, retStl] = ngen_map_return(spelling)
  retNgen = '';
  retCpp = strtrim(spelling);
  ok = false;
  reason = '';
  retStl = ngen_empty_ret_stl();
  s = strtrim(spelling);
  if strcmp(s, 'void')
    ok = true;
    return
  end
  % A std::string / std::vector<arith> return is carried across as an opaque
  % handle to a heap copy, then read back through the STL accessor builtins.
  stl = ngen_cpp_stl_type(s);
  if stl.is_stl
    retNgen = 'opaque';
    retStl = struct('kind', stl.kind, 'elem_cpp', stl.elem_cpp, 'elem_ngen', stl.elem_ngen);
    ok = true;
    return
  end
  if ~isempty(stl.reason)
    reason = ['return type ''', s, ''' is unsupported (', stl.reason, ')'];
    return
  end
  [ngenType, tok, treason] = ngen_cpp_scalar_type(s);
  if ~tok
    reason = ['return type ''', s, ''' is unsupported (', treason, ')'];
    return
  end
  retNgen = ngenType;
  ok = true;
end
%=============================================================================
function s = ngen_empty_ret_stl()
  s = struct('kind', '', 'elem_cpp', '', 'elem_ngen', '');
end
%=============================================================================
% Map ONE C++ type spelling onto an ngen SCALAR TYPE via the shared C type table.
% Only a by-value scalar binds; pointers, references, arrays, char*/strings,
% class-by-value and templates are rejected with a reason.
function [ngenType, ok, reason] = ngen_cpp_scalar_type(spelling)
  ngenType = '';
  ok = false;
  reason = '';
  s = strtrim(spelling);
  if isempty(s)
    reason = 'empty type';
    return
  end
  m = ngen_map_c_type(ngen_c_tokenize(s));
  switch m.category
    case 'scalar'
      ngenType = m.ngen_type;
      ok = true;
    case 'character'
      reason = 'char*/string binding is deferred';
    case 'array'
      reason = 'pointer/array parameter binding is deferred';
    case 'opaque'
      reason = 'pointer/opaque parameter binding is deferred';
    case 'void'
      reason = 'void by value';
    otherwise
      if ~isempty(m.reason)
        reason = m.reason;
      else
        reason = 'unsupported type';
      end
  end
end
%=============================================================================
% Gateway descriptor for a constructor: scalar inputs by value, an opaque
% (uint64) handle output (the returned pointer).
function F = ngen_ctor_gateway(builtin, params, moduleName, namespace)
  F = ngen_gateway_base(builtin, moduleName, namespace);
  [V, idx] = ngen_append_input_vars(struct([]), 0, params);
  idx = idx + 1;
  V(idx).NAME = 'handle';
  V(idx).TYPE = 'opaque';
  V(idx).MODE = 'output';
  F.VARIABLES = V;
end
%=============================================================================
% Append the gateway INPUT variables for a bound parameter list. A scalar or
% string parameter is one input variable; a std::vector parameter is two - the
% element array and an int64 element count (NAME_len) that the shim reads to
% rebuild the vector - emitted in that order to match the shim signature.
function [V, idx] = ngen_append_input_vars(V, idx, params)
  for k = 1:numel(params)
    idx = idx + 1;
    V(idx).NAME = params(k).name;
    V(idx).TYPE = params(k).ngen_type;
    V(idx).MODE = 'input';
    if strcmp(params(k).stl_kind, 'string')
      % A std::string parameter arrives as a char ROW-string (1-by-n), not a
      % scalar: exempt it from the gateway's scalar-dimension check.
      V(idx).NO_DIMENSIONS_CHECK = true;
    end
    if strcmp(params(k).stl_kind, 'vector')
      idx = idx + 1;
      V(idx).NAME = [params(k).name, '_len'];
      V(idx).TYPE = 'int64';
      V(idx).MODE = 'input';
    end
  end
end
%=============================================================================
% Gateway descriptor for a method: opaque self handle input, scalar inputs by
% value, then (unless void) a scalar output for the native return value.
function F = ngen_method_gateway(builtin, params, retNgen, moduleName, namespace)
  F = ngen_gateway_base(builtin, moduleName, namespace);
  V = struct([]);
  idx = 1;
  V(idx).NAME = 'self';
  V(idx).TYPE = 'opaque';
  V(idx).MODE = 'input';
  [V, idx] = ngen_append_input_vars(V, idx, params);
  if ~isempty(retNgen)
    idx = idx + 1;
    V(idx).NAME = 'result';
    V(idx).TYPE = retNgen;
    V(idx).MODE = 'output';
  end
  F.VARIABLES = V;
end
%=============================================================================
% Gateway descriptor for a destructor: opaque self handle input, void return.
function F = ngen_dtor_gateway(builtin, moduleName, namespace)
  F = ngen_gateway_base(builtin, moduleName, namespace);
  V = struct([]);
  V(1).NAME = 'self';
  V(1).TYPE = 'opaque';
  V(1).MODE = 'input';
  F.VARIABLES = V;
end
%=============================================================================
function F = ngen_gateway_base(builtin, moduleName, namespace)
  F = struct();
  F.NELSON_NAME = builtin;
  F.NELSON_NAMESPACE = namespace;
  F.MODULE_NAME = moduleName;
  F.SYMBOL = builtin;
  F.LANGUAGE = 'c';
  F.CALLING = 'byval';
  F.VARIABLES = struct([]);
end
%=============================================================================
% Count how many methods share each name (for overload disambiguation).
function counts = ngen_method_name_counts(methods)
  counts = struct();
  for k = 1:numel(methods)
    m = methods{k};
    if isfield(m, 'operator') && logical(m.operator)
      continue
    end
    key = ngen_count_key(char(m.name));
    if isfield(counts, key)
      counts.(key) = counts.(key) + 1;
    else
      counts.(key) = 1;
    end
  end
end
%=============================================================================
% A struct-fieldname-safe key for a method name (operators are already excluded,
% but keep the key strictly alphanumeric just in case).
function key = ngen_count_key(name)
  key = ['m_', regexprep(name, '[^A-Za-z0-9_]', '_')];
end
%=============================================================================
function s = ngen_params_signature(jsonParams)
  list = ngen_param_cell(jsonParams);
  parts = {};
  for k = 1:numel(list)
    parts{end + 1} = char(list{k}.type);
  end
  s = strjoin(parts, ', ');
end
%=============================================================================
function s = ngen_method_signature(qualified, m)
  cst = '';
  if isfield(m, 'const') && logical(m.const)
    cst = ' const';
  end
  s = [char(m.ret), ' ', qualified, '::', char(m.name), '(', ...
    ngen_params_signature(m.params), ')', cst];
end
%=============================================================================
% Normalize a JSON param list to a cell of scalar structs.
function c = ngen_param_cell(jsonParams)
  c = {};
  if isempty(jsonParams)
    return
  end
  if iscell(jsonParams)
    c = jsonParams;
  elseif isstruct(jsonParams)
    c = num2cell(jsonParams);
  else
    c = {jsonParams};
  end
end
%=============================================================================
% A safe C identifier for a parameter (fill an unnamed param with argN).
function nm = ngen_param_name(p, k)
  nm = '';
  if isfield(p, 'name')
    nm = char(p.name);
  end
  if isempty(nm)
    nm = ['arg', int2str(k)];
  end
end
%=============================================================================
function a = ngen_empty_binding()
  a = struct('builtin', {}, 'member', {}, 'nargs', {}, 'overloaded', {}, ...
    'ret_void', {}, 'param_classes', {}, 'inherited', {}, 'arg_list', {}, 'ret_stl', {});
end
%=============================================================================
% The forwarded Nelson argument list (after the object handle) a bound member
% presents to its shim builtin. When no parameter needs marshalling the historic
% 'varargin{:}' splice is kept (byte-identical). A std::vector parameter expands
% to two builtin arguments: the array and its element count numel(varargin{i}).
function s = ngen_marshal_arg_list(params)
  hasVec = false;
  for k = 1:numel(params)
    if strcmp(params(k).stl_kind, 'vector')
      hasVec = true;
      break
    end
  end
  if ~hasVec
    s = 'varargin{:}';
    return
  end
  parts = {};
  for k = 1:numel(params)
    a = ['varargin{', int2str(k), '}'];
    if strcmp(params(k).stl_kind, 'vector')
      parts{end + 1} = a;
      parts{end + 1} = ['numel(', a, ')'];
    else
      parts{end + 1} = a;
    end
  end
  s = strjoin(parts, ', ');
end
%=============================================================================
% The Nelson class() names of a bound parameter list, one per parameter, for
% argument-class overload dispatch. An entry is '' when the parameter has no
% single dispatch class (then that position is not class-checked).
function classes = ngen_param_classes(params)
  classes = {};
  for k = 1:numel(params)
    classes{end + 1} = ngen_nelson_class_of_type(params(k).ngen_type);
  end
end
%=============================================================================
function a = ngen_empty_gateway_array()
  a = struct('NELSON_NAME', {}, 'NELSON_NAMESPACE', {}, 'MODULE_NAME', {}, ...
    'SYMBOL', {}, 'LANGUAGE', {}, 'CALLING', {}, 'VARIABLES', {});
end
%=============================================================================
function a = ngen_empty_shim_array()
  a = struct('builtin', {}, 'kind', {}, 'cpp_class', {}, 'cpp_member', {}, ...
    'params', {}, 'ret_ngen', {}, 'ret_cpp', {}, 'const_method', {}, 'ret_stl', {});
end
%=============================================================================
function a = ngen_empty_param_array()
  a = struct('name', {}, 'cpp_type', {}, 'ngen_type', {}, ...
    'stl_kind', {}, 'elem_cpp', {}, 'elem_ngen', {});
end
%=============================================================================
function a = ngen_empty_param_json()
  a = struct('name', {}, 'type', {});
end
%=============================================================================
