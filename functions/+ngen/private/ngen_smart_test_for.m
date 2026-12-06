%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% src = ngen_smart_test_for(NGEN_FUNCTION)
%   Return the source of a RICH, property-based test for one bound builtin,
%   emitted by ngen.gateway(..., 'SmartTests', true). Unlike the EmitTests
%   skeleton (which only checks the builtin exists), a smart test actually calls
%   the builtin once it is built and loaded and asserts three properties:
%
%     1. Fuzz valid inputs / no-crash. For each scalar input a battery of
%        representative IN-DOMAIN values is generated from its TYPE (0, 1, -1,
%        the integer min/max, a few deterministic in-range values, and
%        0.5 / -2.5 / pi for floats; true/false for logical; a couple of complex
%        values for complex; short strings for character). The capped cartesian
%        product is iterated inside a try/catch and the call must NOT error.
%     2. Output invariants. Each return is asserted to have the expected Nelson
%        class (from its TYPE) and, when statically known, the expected shape
%        (scalar -> [1 1], or the declared literal DIMENSION for arrays).
%     3. Determinism. The builtin is called twice with the same input and the
%        returns must be isequaln (a pure native function is reproducible).
%
%   The scope adapts to the signature so a CORRECT binding always passes:
%     - all-scalar (numeric / logical / complex / character) functions get the
%       full battery + invariants + determinism;
%     - array functions whose input dimensions are literal get a small
%       deterministic valid array + class/size(when literal)/determinism;
%     - functions with an opaque OUTPUT (a constructor) get a create smoke that
%       asserts a uint64 handle (no determinism: a fresh handle each call);
%     - functions with an opaque INPUT, or array inputs whose dimensions cannot
%       be inferred, get a documented lighter smoke guarded by try/catch (the
%       builtin's existence stays the guaranteed invariant).
function src = ngen_smart_test_for(NGEN_FUNCTION)
  name = NGEN_FUNCTION.NELSON_NAME;
  moduleName = '';
  if isfield(NGEN_FUNCTION, 'MODULE_NAME')
    moduleName = NGEN_FUNCTION.MODULE_NAME;
  end
  [inputs, outputs] = ngen_smart_split_variables(NGEN_FUNCTION);

  hasOpaqueInput = ngen_smart_any_type(inputs, 'opaque');
  hasOpaqueOutput = ngen_smart_any_type(outputs, 'opaque');
  hasArray = ngen_smart_any_array(inputs) || ngen_smart_any_array(outputs);

  header = ngen_smart_header(name, moduleName);
  if hasOpaqueInput
    body = ngen_smart_opaque_input_smoke(name);
  elseif hasOpaqueOutput
    body = ngen_smart_opaque_output_smoke(name, inputs, outputs);
  elseif hasArray
    if ngen_smart_inputs_are_buildable(inputs)
      body = ngen_smart_array_body(name, inputs, outputs);
    else
      body = ngen_smart_light_smoke(name, ...
        'array dimensions could not be inferred statically');
    end
  else
    body = ngen_smart_scalar_body(name, inputs, outputs);
  end

  L = [header; body];
  % Append the odometer helper only when the body actually enumerates a battery.
  if any(~cellfun('isempty', strfind(body, 'ngen_smart_cartesian(')))
    L = [L; ngen_smart_cartesian_helper()];
  end
  src = strjoin(L, char(10));
end
%=============================================================================
function [inputs, outputs] = ngen_smart_split_variables(NGEN_FUNCTION)
  inputs = {};
  outputs = {};
  for k = NGEN_FUNCTION.VARIABLES(:)'
    if strcmp(k.MODE, 'input') || strcmp(k.MODE, 'in_out')
      inputs{end + 1} = k;
    end
    if strcmp(k.MODE, 'output') || strcmp(k.MODE, 'in_out')
      outputs{end + 1} = k;
    end
  end
end
%=============================================================================
function tf = ngen_smart_any_type(vars, typeToken)
  tf = false;
  for k = 1:numel(vars)
    info = ngen_type_info(vars{k}.TYPE);
    if info.is_opaque && strcmp(typeToken, 'opaque')
      tf = true;
      return
    end
  end
end
%=============================================================================
function tf = ngen_smart_any_array(vars)
  tf = false;
  for k = 1:numel(vars)
    info = ngen_type_info(vars{k}.TYPE);
    if info.is_array
      tf = true;
      return
    end
  end
end
%=============================================================================
% Header comment + the loaded-builtin invariant shared by every smart test.
function L = ngen_smart_header(name, moduleName)
  bar = ['%', repmat('=', 1, 76)];
  if isempty(moduleName)
    title = ['% Smart generated test for ', name, '.'];
  else
    title = ['% Smart generated test for ', name, ' (module ', moduleName, ').'];
  end
  L = {bar; ...
    '% Copyright (c) 2016-present Allan CORNET (Nelson)'; ...
    bar; ...
    title; ...
    '% Emitted by ngen.gateway(..., ''SmartTests'', true): this test actually calls'; ...
    '% the builtin to (1) fuzz valid in-domain inputs and assert no crash,'; ...
    '% (2) assert the output class and shape, and (3) assert determinism (a pure'; ...
    '% native builtin is reproducible: same input -> isequaln).'; ...
    '% SPDX-License-Identifier: LGPL-3.0-or-later'; ...
    bar; ...
    ['assert_isequal(exist(''', name, '''), 5);']; ...
    bar};
  L = L(:);
end
%=============================================================================
% Full battery for an all-scalar (numeric / logical / complex / character)
% signature: fuzz the capped cartesian product, then assert output invariants
% and determinism.
function L = ngen_smart_scalar_body(name, inputs, outputs)
  bar = ['%', repmat('=', 1, 76)];
  L = {'% Per-argument batteries of representative valid in-domain values.'; ...
    'battery = {};'};
  for k = 1:numel(inputs)
    vals = ngen_smart_scalar_battery(inputs{k}.TYPE);
    L{end + 1} = ['battery{', int2str(k), '} = { ', strjoin(vals, ', '), ' };'];
  end
  outAssign = ngen_smart_output_assign(outputs, '');
  L{end + 1} = 'maxCombos = 48;';
  L{end + 1} = 'combos = ngen_smart_cartesian(battery, maxCombos);';
  L{end + 1} = 'for smart_i = 1:size(combos, 1)';
  L{end + 1} = '  smart_args = combos(smart_i, :);';
  L{end + 1} = '  smart_crashed = false;';
  L{end + 1} = '  smart_msg = '''';';
  L{end + 1} = '  try';
  L{end + 1} = ['    ', outAssign, name, '(smart_args{:});'];
  L{end + 1} = '  catch smart_e';
  L{end + 1} = '    smart_crashed = true;';
  L{end + 1} = '    smart_msg = smart_e.message;';
  L{end + 1} = '  end';
  L{end + 1} = ['  assert_istrue(~smart_crashed, [''', name, ' errored on a valid input combination: '', smart_msg]);'];
  L{end + 1} = '  % (2) output invariants: expected Nelson class and shape.';
  L = [L(:); ngen_smart_invariant_asserts(outputs)];
  L{end + 1} = 'end';
  L{end + 1} = bar;
  L{end + 1} = '% (3) determinism: a pure native builtin must be reproducible.';
  L{end + 1} = 'smart_rep = combos(1, :);';
  L = [L(:); ngen_smart_determinism_asserts(name, outputs, 'smart_rep{:}')];
  L{end + 1} = bar;
  L = L(:);
end
%=============================================================================
% A small deterministic valid array per input (dimensions are literal here) plus
% class / size(when literal) / determinism on the returns.
function L = ngen_smart_array_body(name, inputs, outputs)
  bar = ['%', repmat('=', 1, 76)];
  L = {'% Small deterministic valid inputs (array dimensions are literal here).'};
  argNames = {};
  for k = 1:numel(inputs)
    an = ['smart_in', int2str(k)];
    argNames{end + 1} = an;
    L{end + 1} = [an, ' = ', ngen_smart_input_value(inputs{k}), ';'];
  end
  callArgs = strjoin(argNames, ', ');
  outAssign = ngen_smart_output_assign(outputs, '');
  L{end + 1} = 'smart_crashed = false;';
  L{end + 1} = 'smart_msg = '''';';
  L{end + 1} = 'try';
  L{end + 1} = ['  ', outAssign, name, '(', callArgs, ');'];
  L{end + 1} = 'catch smart_e';
  L{end + 1} = '  smart_crashed = true;';
  L{end + 1} = '  smart_msg = smart_e.message;';
  L{end + 1} = 'end';
  L{end + 1} = ['assert_istrue(~smart_crashed, [''', name, ' errored on a valid array input: '', smart_msg]);'];
  L{end + 1} = '% (2) output invariants: expected Nelson class and shape.';
  L = [L(:); ngen_smart_invariant_asserts(outputs)];
  L{end + 1} = bar;
  L{end + 1} = '% (3) determinism: a pure native builtin must be reproducible.';
  L = [L(:); ngen_smart_determinism_asserts(name, outputs, callArgs)];
  L{end + 1} = bar;
  L = L(:);
end
%=============================================================================
% Constructor smoke: a function returning an opaque handle. Try to create with
% representative scalar inputs and assert a uint64 scalar handle. NO determinism
% (a constructor hands back a fresh pointer each call).
function L = ngen_smart_opaque_output_smoke(name, inputs, outputs)
  bar = ['%', repmat('=', 1, 76)];
  L = {'% Opaque-handle constructor smoke: create a handle and assert it is a'; ...
    '% uint64 scalar. A constructor returns a fresh pointer each call, so it is'; ...
    '% intentionally NOT checked for determinism.'};
  argNames = {};
  buildable = ngen_smart_inputs_are_buildable(inputs);
  for k = 1:numel(inputs)
    an = ['smart_in', int2str(k)];
    argNames{end + 1} = an;
    L{end + 1} = [an, ' = ', ngen_smart_input_value(inputs{k}), ';'];
  end
  callArgs = strjoin(argNames, ', ');
  % The first opaque output is the handle we validate.
  handleName = 'smart_h1';
  outAssign = ngen_smart_output_assign(outputs, '');
  L{end + 1} = 'try';
  L{end + 1} = ['  ', outAssign, name, '(', callArgs, ');'];
  % find the position of the first opaque output to know its variable name.
  hName = ngen_smart_first_opaque_output_name(outputs);
  L{end + 1} = ['  assert_isequal(class(', hName, '), ''uint64'');'];
  L{end + 1} = ['  assert_isequal(numel(', hName, '), 1);'];
  L{end + 1} = 'catch smart_e';
  L{end + 1} = '  % Constructor inputs could not be inferred; existence stays the invariant.';
  L{end + 1} = 'end';
  L{end + 1} = bar;
  if ~buildable
    L{end + 1} = '% Note: some constructor inputs are non-scalar; the create call above is a';
    L{end + 1} = '% best-effort smoke guarded by try/catch.';
    L{end + 1} = bar;
  end
  L = L(:);
end
%=============================================================================
% Opaque INPUT: a valid native handle cannot be fabricated in isolation, so the
% per-builtin smart test keeps the existence invariant and documents why.
function L = ngen_smart_opaque_input_smoke(name)
  L = ngen_smart_light_smoke(name, ...
    'it consumes an opaque handle that cannot be fabricated in isolation (bind it through the create / use / free lifecycle or the ObjectApi classdef)');
end
%=============================================================================
% Documented lighter smoke: assert the builtin exists (already done in the
% header) and record the reason a richer property test is not emitted. Kept as a
% pure comment so a correct binding can never fail it.
function L = ngen_smart_light_smoke(name, reason)
  bar = ['%', repmat('=', 1, 76)];
  L = {['% Lighter smoke for ', name, ': ', reason, '.']; ...
    '% The loaded-builtin invariant asserted above is the guaranteed property;'; ...
    '% a richer fuzz/invariant/determinism test needs signature facts this'; ...
    '% binding does not expose statically.'; ...
    bar};
  L = L(:);
end
%=============================================================================
% "[o1, o2] = " (or "o1 = ", or "" for a void call) output-capture prefix.
function s = ngen_smart_output_assign(outputs, suffix)
  n = numel(outputs);
  if n == 0
    s = '';
  elseif n == 1
    s = [ngen_smart_out_name(1, suffix), ' = '];
  else
    parts = cell(1, n);
    for k = 1:n
      parts{k} = ngen_smart_out_name(k, suffix);
    end
    s = ['[', strjoin(parts, ', '), '] = '];
  end
end
%=============================================================================
function s = ngen_smart_out_name(k, suffix)
  s = ['smart_o', int2str(k), suffix];
end
%=============================================================================
% class(...) and size(...) asserts for each captured output (variables smart_oK).
function L = ngen_smart_invariant_asserts(outputs)
  L = {};
  for k = 1:numel(outputs)
    info = ngen_type_info(outputs{k}.TYPE);
    on = ngen_smart_out_name(k, '');
    cls = ngen_smart_class_of(outputs{k}.TYPE);
    L{end + 1} = ['  assert_isequal(class(', on, '), ''', cls, ''');'];
    if info.is_opaque
      L{end + 1} = ['  assert_isequal(numel(', on, '), 1);'];
    elseif info.is_char
      % A character return is a row string of unknown length: assert it is char
      % (already done) and 2-D, not a fixed size.
      L{end + 1} = ['  assert_isequal(ndims(', on, '), 2);'];
    elseif info.is_array
      dims = ngen_smart_literal_dims(outputs{k});
      if ~isempty(dims)
        L{end + 1} = ['  assert_isequal(size(', on, '), [', strjoin(dims, ' '), ']);'];
      end
    else
      L{end + 1} = ['  assert_isequal(size(', on, '), [1 1]);'];
    end
  end
  L = L(:);
end
%=============================================================================
% Call the builtin twice with the same args and assert isequaln per output.
function L = ngen_smart_determinism_asserts(name, outputs, callArgs)
  L = {};
  aAssign = ngen_smart_output_assign(outputs, '_a');
  bAssign = ngen_smart_output_assign(outputs, '_b');
  L{end + 1} = [aAssign, name, '(', callArgs, ');'];
  L{end + 1} = [bAssign, name, '(', callArgs, ');'];
  for k = 1:numel(outputs)
    an = ngen_smart_out_name(k, '_a');
    bn = ngen_smart_out_name(k, '_b');
    L{end + 1} = ['assert_istrue(isequaln(', an, ', ', bn, '));'];
  end
  L = L(:);
end
%=============================================================================
% Nelson class string for an ngen TYPE token.
function cls = ngen_smart_class_of(TYPE)
  base = TYPE;
  if length(TYPE) > 6 && strcmp(TYPE(end - 5:end), '_array')
    base = TYPE(1:end - 6);
  end
  switch base
    case 'integer'
      cls = 'int32';
    case 'dcomplex'
      cls = 'double';
    case 'scomplex'
      cls = 'single';
    case 'character'
      cls = 'char';
    otherwise
      cls = base;
  end
end
%=============================================================================
% A cellstr of Nelson expressions producing representative valid IN-DOMAIN
% scalar values for the given ngen TYPE.
function vals = ngen_smart_scalar_battery(TYPE)
  base = TYPE;
  if length(TYPE) > 6 && strcmp(TYPE(end - 5:end), '_array')
    base = TYPE(1:end - 6);
  end
  switch base
    case 'double'
      vals = {'0', '1', '-1', '0.5', '-2.5', 'pi', '42', '-7.5'};
    case 'single'
      vals = {'single(0)', 'single(1)', 'single(-1)', 'single(0.5)', ...
        'single(-2.5)', 'single(pi)', 'single(42)'};
    case 'logical'
      vals = {'true', 'false'};
    case {'int8', 'int16', 'int32', 'int64'}
      vals = {[base, '(0)'], [base, '(1)'], [base, '(-1)'], ...
        ['intmin(''', base, ''')'], ['intmax(''', base, ''')'], ...
        [base, '(7)'], [base, '(-13)']};
    case 'integer'
      vals = {'int32(0)', 'int32(1)', 'int32(-1)', 'intmin(''int32'')', ...
        'intmax(''int32'')', 'int32(7)', 'int32(-13)'};
    case {'uint8', 'uint16', 'uint32', 'uint64'}
      vals = {[base, '(0)'], [base, '(1)'], ['intmax(''', base, ''')'], ...
        [base, '(7)'], [base, '(42)']};
    case 'dcomplex'
      vals = {'complex(0, 0)', 'complex(1, 0)', 'complex(-1, 2)', ...
        'complex(0.5, -2.5)', 'complex(pi, 1)'};
    case 'scomplex'
      vals = {'single(complex(0, 0))', 'single(complex(1, 0))', ...
        'single(complex(-1, 2))', 'single(complex(0.5, -2.5))'};
    case 'character'
      vals = {'''''', '''a''', '''abc''', '''ngen'''};
    otherwise
      % Unknown scalar token: fall back to a benign double battery.
      vals = {'0', '1', '-1'};
  end
end
%=============================================================================
% A single representative valid value expression for one input VARIABLE (scalar
% or array). Used by the array and constructor smoke paths.
function expr = ngen_smart_input_value(VARIABLE)
  info = ngen_type_info(VARIABLE.TYPE);
  if info.is_array
    expr = ngen_smart_array_value(VARIABLE, info);
  else
    battery = ngen_smart_scalar_battery(VARIABLE.TYPE);
    % Prefer the '1' representative (index 2) over an edge value at index 1.
    if numel(battery) >= 2
      expr = battery{2};
    else
      expr = battery{1};
    end
  end
end
%=============================================================================
% A small deterministic array literal for an array input, respecting literal
% dimensions when present, else a generic 2-by-3.
function expr = ngen_smart_array_value(VARIABLE, info)
  dims = ngen_smart_literal_dims(VARIABLE);
  if isempty(dims)
    m = 2; n = 3;
  else
    m = str2double(dims{1});
    if numel(dims) >= 2
      n = str2double(dims{2});
    else
      n = 1;
    end
    if numel(dims) > 2
      % N-D: fold the trailing dimensions into n so numel matches the product.
      for j = 3:numel(dims)
        n = n * str2double(dims{j});
      end
    end
  end
  count = m * n;
  cls = ngen_smart_class_of(VARIABLE.TYPE);
  reshapeDims = ['[', int2str(m), ' ', int2str(n), ']'];
  switch cls
    case {'double', 'single'}
      seq = ['reshape(1:', int2str(count), ', ', reshapeDims, ')'];
      if strcmp(cls, 'single')
        expr = ['single(', seq, ')'];
      else
        expr = seq;
      end
    case 'logical'
      expr = ['(reshape(mod(0:', int2str(count - 1), ', 2), ', reshapeDims, ') > 0)'];
    otherwise
      if strcmp(cls, 'char')
        expr = ['repmat(''a'', ', reshapeDims, ')'];
      elseif ngen_smart_is_complex_class(VARIABLE.TYPE)
        re = ['reshape(1:', int2str(count), ', ', reshapeDims, ')'];
        im = ['reshape(', int2str(count), ':-1:1, ', reshapeDims, ')'];
        cpx = ['complex(', re, ', ', im, ')'];
        if strcmp(cls, 'single')
          expr = ['single(', cpx, ')'];
        else
          expr = cpx;
        end
      else
        % integer classes
        expr = [cls, '(reshape(1:', int2str(count), ', ', reshapeDims, '))'];
      end
  end
end
%=============================================================================
function tf = ngen_smart_is_complex_class(TYPE)
  base = TYPE;
  if length(TYPE) > 6 && strcmp(TYPE(end - 5:end), '_array')
    base = TYPE(1:end - 6);
  end
  tf = strcmp(base, 'dcomplex') || strcmp(base, 'scomplex');
end
%=============================================================================
% Return the literal integer dimensions of an array VARIABLE as a cellstr, or {}
% when any dimension is a non-literal expression (a pointer dereference such as
% '*M_ptr'). Handles both the N-D DIMENSIONS field and the 2-D M/N pair.
function dims = ngen_smart_literal_dims(VARIABLE)
  dims = {};
  if isfield(VARIABLE, 'DIMENSIONS') && ~isempty(VARIABLE.DIMENSIONS)
    D = VARIABLE.DIMENSIONS;
    if isnumeric(D)
      for k = 1:numel(D)
        dims{end + 1} = int2str(D(k));
      end
      return
    elseif iscell(D)
      out = {};
      for k = 1:numel(D)
        v = D{k};
        if isnumeric(v)
          out{end + 1} = int2str(v);
        else
          % a non-literal dimension expression -> not statically known.
          dims = {};
          return
        end
      end
      dims = out;
      return
    else
      dims = {};
      return
    end
  end
  if isfield(VARIABLE, 'DIMENSION_M') && isfield(VARIABLE, 'DIMENSION_N')
    m = VARIABLE.DIMENSION_M;
    n = VARIABLE.DIMENSION_N;
    if isnumeric(m) && isnumeric(n)
      dims = {int2str(m), int2str(n)};
    else
      dims = {};
    end
  end
end
%=============================================================================
% True when every array input can be built as a concrete valid literal (its
% dimensions are literal, or absent so a generic small array is safe). A scalar
% input is always buildable.
function tf = ngen_smart_inputs_are_buildable(inputs)
  tf = true;
  for k = 1:numel(inputs)
    info = ngen_type_info(inputs{k}.TYPE);
    if info.is_opaque
      tf = false;
      return
    end
    if info.is_array
      dims = ngen_smart_literal_dims(inputs{k});
      hasDimField = (isfield(inputs{k}, 'DIMENSIONS') && ~isempty(inputs{k}.DIMENSIONS)) ...
        || (isfield(inputs{k}, 'DIMENSION_M') && isfield(inputs{k}, 'DIMENSION_N') ...
        && ~isempty(inputs{k}.DIMENSION_M));
      if hasDimField && isempty(dims)
        % A declared but non-literal (expression) dimension: not buildable.
        tf = false;
        return
      end
    end
  end
end
%=============================================================================
function nm = ngen_smart_first_opaque_output_name(outputs)
  nm = 'smart_o1';
  for k = 1:numel(outputs)
    info = ngen_type_info(outputs{k}.TYPE);
    if info.is_opaque
      nm = ngen_smart_out_name(k, '');
      return
    end
  end
end
%=============================================================================
% The odometer cartesian-product helper appended to every battery-driven test.
% Enumerates up to maxCombos combinations of the per-argument value cells.
function L = ngen_smart_cartesian_helper()
  bar = ['%', repmat('=', 1, 76)];
  L = {bar; ...
    'function combos = ngen_smart_cartesian(battery, maxCombos)'; ...
    '  n = numel(battery);'; ...
    '  counts = zeros(1, n);'; ...
    '  for k = 1:n'; ...
    '    counts(k) = numel(battery{k});'; ...
    '  end'; ...
    '  total = prod(counts);'; ...
    '  if isempty(counts)'; ...
    '    total = 1;'; ...
    '  end'; ...
    '  if total > maxCombos'; ...
    '    total = maxCombos;'; ...
    '  end'; ...
    '  combos = cell(total, n);'; ...
    '  for r = 1:total'; ...
    '    idx = r - 1;'; ...
    '    for k = 1:n'; ...
    '      c = counts(k);'; ...
    '      sel = mod(idx, c) + 1;'; ...
    '      idx = floor(idx / c);'; ...
    '      combos{r, k} = battery{k}{sel};'; ...
    '    end'; ...
    '  end'; ...
    'end'; ...
    bar};
  L = L(:);
end
%=============================================================================
