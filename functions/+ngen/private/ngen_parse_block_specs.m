%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% specs = ngen_parse_block_specs(SPEC)
%   Parse and normalize the 'Blocks' specification passed to ngen.blocklib into
%   a struct array with one fully-populated element per block. SPEC is either a
%   struct array (one element per block) or a character vector / string naming a
%   JSON file that holds an array of block specs.
%
%   Each normalized element has the fields:
%     .type          char, a valid identifier (unique across the library)
%     .label         char, human-readable palette label
%     .phases        cellstr of nflow phases (INIT/OUTPUT/ALGEBRAIC/AFTER_STEP/UPDATE)
%     .inports       struct array of ports (.x,.y,.side), left side
%     .outports      struct array of ports (.x,.y,.side), right side
%     .inputCount    number of input ports
%     .outputCount   number of output ports
%     .width/.height block geometry (double)
%     .params        struct array with .name (char) and .default (double|char)
%     .formula       char, '' when the block has no formula
%     .inputDefault  double, value used for unconnected inputs
%     .stateName     char, '' for algebraic blocks, else the accumulator name
%     .stateInit     double, initial accumulator value
function specs = ngen_parse_block_specs(NGEN_SPEC)
  raw = ngen_load_raw_specs(NGEN_SPEC);
  specs = ngen_empty_spec();
  seen = {};
  for k = 1:numel(raw)
    b = ngen_normalize_one(raw{k}, k);
    if any(strcmp(seen, b.type))
      error('ngen:invalidBlockSpecDuplicateBlockTypeS', 'duplicate block type "%s".', b.type);
    end
    seen{end + 1} = b.type;
    specs(end + 1) = b; %#ok<AGROW>
  end
  if isempty(specs)
    error('ngen:invalidBlockSpecBlocksSpecifiesNoBlock', 'Blocks specifies no block.');
  end
end
%=============================================================================
function raw = ngen_load_raw_specs(spec)
  if ischar(spec) || (isstring(spec) && isscalar(spec))
    p = char(spec);
    if ~isfile(p)
      error('ngen:blockSpecFileNotFound', 'block spec file not found: %s', p);
    end
    try
      spec = jsondecode(p, '-file');
    catch
      error('ngen:invalidBlockSpecBlockSpecFileNot', 'block spec file is not valid JSON: %s', p);
    end
  end
  if iscell(spec)
    raw = spec;
    return
  end
  if ~isstruct(spec)
    error('ngen:invalidBlockSpecBlocksStructArrayJson', 'Blocks must be a struct array or a JSON file path.');
  end
  raw = cell(1, numel(spec));
  for k = 1:numel(spec)
    raw{k} = spec(k);
  end
end
%=============================================================================
function s = ngen_empty_spec()
  s = struct('type', {}, 'label', {}, 'phases', {}, 'inports', {}, 'outports', {}, ...
    'inputCount', {}, 'outputCount', {}, 'width', {}, 'height', {}, 'params', {}, ...
    'formula', {}, 'inputDefault', {}, 'stateName', {}, 'stateInit', {});
end
%=============================================================================
function b = ngen_normalize_one(r, idx)
  if ~isstruct(r)
    error('ngen:invalidBlockSpecBlockDNotStruct', 'block #%d: not a struct.', idx);
  end
  if ~isfield(r, 'type') || isempty(r.type)
    error('ngen:invalidBlockSpecBlockDMissingRequired', 'block #%d: missing required field "type".', idx);
  end
  type = char(r.type);
  if isempty(regexp(type, '^[A-Za-z_][A-Za-z0-9_]*$', 'once'))
    error('ngen:invalidBlockSpecBlockDTypeValid', 'block #%d: "type" must be a valid identifier.', idx);
  end
  b = struct();
  b.type = type;
  if isfield(r, 'label') && ~isempty(r.label)
    b.label = char(r.label);
  else
    b.label = type;
  end
  b.width = ngen_opt_num(r, 'width', 80);
  b.height = ngen_opt_num(r, 'height', 60);
  % Parameters.
  b.params = ngen_normalize_params(r, type);
  paramNames = {b.params.name};
  % State (stateful accumulator form).
  [b.stateName, b.stateInit] = ngen_normalize_state(r, type, paramNames);
  % Formula and default phases.
  if isfield(r, 'formula') && ~isempty(r.formula)
    b.formula = char(r.formula);
  else
    b.formula = '';
  end
  b.inputDefault = ngen_opt_num(r, 'inputDefault', 0);
  % Phases: explicit, else a sensible default per form.
  b.phases = ngen_normalize_phases(r, type, b.stateName);
  % Ports.
  [b.inports, b.inputCount] = ngen_normalize_ports(r, 'inputs', b.width, b.height, 'left', 0);
  [b.outports, b.outputCount] = ngen_normalize_ports(r, 'outputs', b.width, b.height, 'right', b.width);
  % Validate the formula against the declared inputs/params/state (fails early
  % with a clear message rather than emitting non-compiling C++).
  if ~isempty(b.formula)
    ngen_formula_codegen(b.formula, b.inputCount, b.params, b.stateName);
  end
  % Reorder fields to the documented order.
  b = orderfields(b, {'type', 'label', 'phases', 'inports', 'outports', ...
    'inputCount', 'outputCount', 'width', 'height', 'params', 'formula', ...
    'inputDefault', 'stateName', 'stateInit'});
end
%=============================================================================
function v = ngen_opt_num(r, field, dflt)
  if isfield(r, field) && ~isempty(r.(field))
    v = double(r.(field));
    v = v(1);
  else
    v = dflt;
  end
end
%=============================================================================
function params = ngen_normalize_params(r, type)
  params = struct('name', {}, 'default', {});
  if ~isfield(r, 'params') || isempty(r.params)
    return
  end
  p = r.params;
  reserved = {'dt', 't'};
  if isstruct(p) && isfield(p, 'name') && isfield(p, 'default') && numel(fieldnames(p)) == 2
    % Explicit list: struct array with .name / .default.
    for k = 1:numel(p)
      params(end + 1) = ngen_make_param(char(p(k).name), p(k).default, type, reserved); %#ok<AGROW>
    end
    return
  end
  if isstruct(p) && isscalar(p)
    % Object form: field names are parameter names, values are defaults.
    names = fieldnames(p);
    for k = 1:numel(names)
      params(end + 1) = ngen_make_param(names{k}, p.(names{k}), type, reserved); %#ok<AGROW>
    end
    return
  end
  error('ngen:invalidBlockSpecBlockSParamsStruct', 'block "%s": "params" must be a struct (name -> default) or a struct array with name/default.', type);
end
%=============================================================================
function q = ngen_make_param(name, value, type, reserved)
  if isempty(regexp(name, '^[A-Za-z_][A-Za-z0-9_]*$', 'once'))
    error('ngen:invalidBlockSpecBlockSInvalidParameter', 'block "%s": invalid parameter name "%s".', type, name);
  end
  if any(strcmp(reserved, name)) || ~isempty(regexp(name, '^in[0-9]+$', 'once'))
    error('ngen:invalidBlockSpecBlockSParameterName', 'block "%s": parameter name "%s" is reserved (dt, t, inN).', type, name);
  end
  q = struct('name', name, 'default', ngen_scalar_value(value));
end
%=============================================================================
function v = ngen_scalar_value(value)
  % A parameter default is either numeric or a (string) choice.
  if ischar(value) || (isstring(value) && isscalar(value))
    v = char(value);
  else
    v = double(value);
    v = v(1);
  end
end
%=============================================================================
function [stateName, stateInit] = ngen_normalize_state(r, type, paramNames)
  stateName = '';
  stateInit = 0;
  if ~isfield(r, 'state') || isempty(r.state)
    return
  end
  st = r.state;
  if ischar(st) || (isstring(st) && isscalar(st))
    stateName = char(st);
  elseif isstruct(st) && isscalar(st) && isfield(st, 'name')
    stateName = char(st.name);
    if isfield(st, 'init') && ~isempty(st.init)
      stateInit = double(st.init);
      stateInit = stateInit(1);
    end
  else
    error('ngen:invalidBlockSpecBlockSStateName', 'block "%s": "state" must be a name or a struct with fields name/init.', type);
  end
  if isempty(regexp(stateName, '^[A-Za-z_][A-Za-z0-9_]*$', 'once'))
    error('ngen:invalidBlockSpecBlockSInvalidState', 'block "%s": invalid state name "%s".', type, stateName);
  end
  if any(strcmp({'dt', 't'}, stateName)) || ~isempty(regexp(stateName, '^in[0-9]+$', 'once')) ...
      || any(strcmp(paramNames, stateName))
    error('ngen:invalidBlockSpecBlockSStateName2', 'block "%s": state name "%s" collides with a reserved name or a parameter.', type, stateName);
  end
end
%=============================================================================
function phases = ngen_normalize_phases(r, type, stateName)
  valid = {'INIT', 'OUTPUT', 'ALGEBRAIC', 'AFTER_STEP', 'UPDATE'};
  if isfield(r, 'phases') && ~isempty(r.phases)
    phases = ngen_as_cellstr(r.phases);
    for k = 1:numel(phases)
      phases{k} = upper(char(phases{k}));
      if ~any(strcmp(valid, phases{k}))
        error('ngen:invalidBlockSpecBlockSInvalidPhase', 'block "%s": invalid phase "%s".', type, phases{k});
      end
    end
    return
  end
  if ~isempty(stateName)
    phases = {'INIT', 'OUTPUT'};
  else
    phases = {'ALGEBRAIC'};
  end
end
%=============================================================================
function [ports, count] = ngen_normalize_ports(r, field, width, height, side, xpos)
  ports = struct('x', {}, 'y', {}, 'side', {});
  if ~isfield(r, field) || isempty(r.(field))
    if strcmp(field, 'inputs')
      count = 1; % default: one input
    else
      count = 1; % default: one output
    end
    ports = ngen_even_ports(count, width, height, side, xpos);
    return
  end
  v = r.(field);
  if isnumeric(v) && isscalar(v)
    count = double(v);
    ports = ngen_even_ports(count, width, height, side, xpos);
    return
  end
  % A port list: struct array or cell of structs. Keep provided coordinates,
  % filling missing fields from the even layout.
  list = ngen_blocks_to_cell(v);
  count = numel(list);
  even = ngen_even_ports(count, width, height, side, xpos);
  for k = 1:count
    p = list{k};
    port = even(k);
    if isstruct(p)
      if isfield(p, 'x') && ~isempty(p.x), port.x = double(p.x); end
      if isfield(p, 'y') && ~isempty(p.y), port.y = double(p.y); end
      if isfield(p, 'side') && ~isempty(p.side), port.side = char(p.side); end
    end
    ports(k) = port;
  end
end
%=============================================================================
function ports = ngen_even_ports(count, width, height, side, xpos)
  ports = struct('x', {}, 'y', {}, 'side', {});
  for k = 1:count
    ports(k) = struct('x', xpos, 'y', round(height * k / (count + 1)), 'side', side); %#ok<AGROW>
  end
end
%=============================================================================
