%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% [errors, warnings] = ngen_check_library_json(JSONPATH)
%   Validate an nflow block-library manifest (library.json) against the nflow
%   schema. Required top-level fields: id, title, version, format, and one of
%   native (a plugin name) or builtin (true). Each entry of blocks[] must carry
%   type, label, phases (non-empty) and at least one port (inputs or outputs).
%   Returns cellstr ERRORS and WARNINGS; ERRORS empty means the manifest is
%   schema-valid.
function [errors, warnings] = ngen_check_library_json(jsonPath)
  errors = {};
  warnings = {};
  if ~isfile(jsonPath)
    errors{end + 1} = 'library.json is missing.';
    return
  end
  try
    lib = jsondecode(jsonPath, '-file');
  catch
    errors{end + 1} = 'library.json is not valid JSON.';
    return
  end
  if ~isstruct(lib)
    errors{end + 1} = 'library.json does not decode to an object.';
    return
  end
  required = {'id', 'title', 'version', 'format'};
  for k = 1:numel(required)
    if ~ngen_has_value(lib, required{k})
      errors{end + 1} = ['library.json: missing required field "', required{k}, '".'];
    end
  end
  hasNative = ngen_has_value(lib, 'native');
  hasBuiltin = isfield(lib, 'builtin') && ~isempty(lib.builtin) && islogical(logical(lib.builtin)) && logical(lib.builtin);
  if ~hasNative && ~hasBuiltin
    errors{end + 1} = 'library.json: one of "native" (plugin name) or "builtin": true is required.';
  end
  if ~isfield(lib, 'blocks') || isempty(lib.blocks)
    errors{end + 1} = 'library.json: "blocks" is missing or empty.';
    return
  end
  blocks = ngen_blocks_to_cell(lib.blocks);
  if isempty(blocks)
    errors{end + 1} = 'library.json: "blocks" is missing or empty.';
    return
  end
  for k = 1:numel(blocks)
    b = blocks{k};
    tag = ['block #', int2str(k)];
    if isstruct(b) && ngen_has_value(b, 'type')
      tag = ['block "', char(b.type), '"'];
    end
    if ~isstruct(b)
      errors{end + 1} = [tag, ': not an object.'];
      continue
    end
    if ~ngen_has_value(b, 'type')
      errors{end + 1} = [tag, ': missing required field "type".'];
    end
    if ~ngen_has_value(b, 'label')
      errors{end + 1} = [tag, ': missing required field "label".'];
    end
    if ~isfield(b, 'phases') || isempty(b.phases)
      errors{end + 1} = [tag, ': missing required non-empty field "phases".'];
    end
    hasIn = isfield(b, 'inputs') && ~isempty(b.inputs);
    hasOut = isfield(b, 'outputs') && ~isempty(b.outputs);
    if ~hasIn && ~hasOut
      errors{end + 1} = [tag, ': no ports (at least one of "inputs" or "outputs" is required).'];
    end
  end
end
%=============================================================================
function tf = ngen_has_value(s, field)
  tf = isfield(s, field) && ~isempty(s.(field));
end
%=============================================================================
