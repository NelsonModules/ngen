%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% [rawSpecs, natives, skipped] = ngen_select_scalar_blocks(DESCRIPTORS, PREFIX)
%   Partition the FUNCTIONS descriptors produced by ngen.fromheader into the
%   ones that are a pure scalar-in / scalar-out algebraic map (N real scalar
%   inputs -> one real scalar return) and the ones that are not. Only the former
%   can become a native nflow block whose ALGEBRAIC handler reads the input
%   ports, calls the native C symbol and drives the single output port.
%
%   A function is SELECTED when:
%     - it has exactly one output VARIABLE (the non-void return) and its type is
%       a real scalar (double/single/intN/uintN/logical);
%     - every other VARIABLE has MODE 'input' and a real scalar type.
%   Otherwise it is SKIPPED with a human-readable reason (void return, a
%   pointer/array/string/handle/complex parameter or return, an in-out/output
%   pointer parameter, ...), never silently dropped.
%
%   PREFIX (char, default '') is prepended to the block type as '<prefix>_<name>'
%   so several generated libraries can coexist; '' keeps the bare function name.
%
%   Returns:
%     rawSpecs  cell of raw block-spec structs (type/label/inputs/outputs/phases)
%               ready for ngen_parse_block_specs, one per selected function.
%     natives   cell of native-call info structs {symbol, returnType, argTypes},
%               aligned with rawSpecs (argTypes is a cellstr of C types).
%     skipped   struct array {function, reason} of the rejected functions.
function [rawSpecs, natives, skipped] = ngen_select_scalar_blocks(descriptors, prefix)
  if nargin < 2
    prefix = '';
  end
  prefix = char(prefix);
  rawSpecs = {};
  natives = {};
  skipped = struct('function', {}, 'reason', {});
  for k = 1:numel(descriptors)
    d = descriptors(k);
    [ok, reason, raw, native] = ngen_classify_descriptor(d, prefix);
    if ok
      rawSpecs{end + 1} = raw; %#ok<AGROW>
      natives{end + 1} = native; %#ok<AGROW>
    else
      skipped(end + 1) = struct('function', ngen_descriptor_label(d), 'reason', reason); %#ok<AGROW>
    end
  end
end
%=============================================================================
function [ok, reason, raw, native] = ngen_classify_descriptor(d, prefix)
  ok = false;
  reason = '';
  raw = [];
  native = [];
  vars = d.VARIABLES;
  outIdx = [];
  for j = 1:numel(vars)
    if strcmp(vars(j).MODE, 'output')
      outIdx(end + 1) = j; %#ok<AGROW>
    end
  end
  if isempty(outIdx)
    reason = 'returns void (no scalar value to drive a block output)';
    return
  end
  if numel(outIdx) > 1
    reason = 'more than one output value; not a single scalar map';
    return
  end
  outVar = vars(outIdx);
  retInfo = ngen_cblocks_native_type(outVar.TYPE);
  if ~retInfo.isScalar
    reason = ['return type ''', outVar.TYPE, ''' is not a real scalar (array/string/handle/complex)'];
    return
  end
  % Every non-output variable must be a real scalar input.
  argTypes = {};
  for j = 1:numel(vars)
    if j == outIdx
      continue
    end
    v = vars(j);
    if ~strcmp(v.MODE, 'input')
      reason = ['parameter ''', v.NAME, ''' has mode ''', v.MODE, ...
        ''' (pointer/output); not a pure algebraic scalar map'];
      return
    end
    argInfo = ngen_cblocks_native_type(v.TYPE);
    if ~argInfo.isScalar
      reason = ['parameter ''', v.NAME, ''' type ''', v.TYPE, ...
        ''' is not a real scalar (pointer/array/string/handle/complex)'];
      return
    end
    argTypes{end + 1} = argInfo.cType; %#ok<AGROW>
  end
  % Selected: build the raw block spec and the native-call descriptor.
  type = d.NELSON_NAME;
  if ~isempty(prefix)
    type = [prefix, '_', type];
  end
  label = type;
  if isfield(d, 'DESCRIPTION') && ~isempty(d.DESCRIPTION)
    label = char(d.DESCRIPTION);
  end
  raw = struct('type', type, 'label', label, 'inputs', numel(argTypes), ...
    'outputs', 1, 'phases', {{'ALGEBRAIC'}});
  native = struct('symbol', d.SYMBOL, 'returnType', retInfo.cType, 'argTypes', {argTypes});
  ok = true;
end
%=============================================================================
function name = ngen_descriptor_label(d)
  if isfield(d, 'SYMBOL') && ~isempty(d.SYMBOL)
    name = d.SYMBOL;
  else
    name = d.NELSON_NAME;
  end
end
%=============================================================================
