%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% FUNCTIONS = ngen_resolve_function_descriptors(INPUT)
%   Normalize the first argument of ngen.gateway into a struct array of
%   function descriptors:
%     - a struct (array) is returned unchanged;
%     - a path to a single .json file is decoded (jsondecode -file) into one or
%       more descriptors;
%     - a path to a directory is decoded from every *.json file it contains, in
%       sorted order, and the descriptors are concatenated.
%   Descriptors coming from JSON that declare different top-level fields are
%   reconciled to a common field set (missing fields default to '') so they can
%   form a single struct array. Raises ngen:* on empty/invalid input.
function FUNCTIONS = ngen_resolve_function_descriptors(input)
  if isstruct(input)
    FUNCTIONS = input;
    return
  end
  p = char(input);
  files = {};
  if isdir(p)
    d = dir([p, '/*.json']);
    names = {};
    for k = 1:numel(d)
      if ~d(k).isdir
        names{end + 1} = d(k).name;
      end
    end
    names = sort(names);
    for k = 1:numel(names)
      files{end + 1} = [p, '/', names{k}];
    end
    if isempty(files)
      error('ngen:noDescriptorsFound', 'no .json descriptor files found in directory: %s', p);
    end
  elseif isfile(p)
    files = {p};
  else
    error('ngen:descriptorPathNotFound', 'descriptor path not found: %s', p);
  end
  % Decode each file into one or more scalar-struct descriptors.
  collected = {};
  for k = 1:numel(files)
    decoded = jsondecode(files{k}, '-file');
    if ~isstruct(decoded)
      error('ngen:invalidDescriptor', 'descriptor file does not decode to a struct: %s', files{k});
    end
    for j = 1:numel(decoded)
      collected{end + 1} = decoded(j);
    end
  end
  FUNCTIONS = ngen_concat_descriptors(collected);
end
%=============================================================================
function FUNCTIONS = ngen_concat_descriptors(items)
  % Union of top-level field names across all descriptors, preserving the
  % order in which fields first appear.
  allFields = {};
  for k = 1:numel(items)
    fn = fieldnames(items{k});
    for j = 1:numel(fn)
      if ~any(strcmp(allFields, fn{j}))
        allFields{end + 1} = fn{j};
      end
    end
  end
  FUNCTIONS = struct([]);
  for k = 1:numel(items)
    item = items{k};
    for j = 1:numel(allFields)
      f = allFields{j};
      if isfield(item, f)
        FUNCTIONS(k).(f) = item.(f);
      else
        FUNCTIONS(k).(f) = '';
      end
    end
  end
end
%=============================================================================
