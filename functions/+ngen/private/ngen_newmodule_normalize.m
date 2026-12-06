%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Validate and complete a raw new-module option set. Shared by the GUI verb
% (ngen.newmodule) and the headless scaffolding core so both apply the same
% rules. Raises ngen:* on invalid input.
function o = ngen_newmodule_normalize(opts)
  arguments
    opts struct
  end
  o = struct();
  o.destination = local_field(opts, 'destination', '');
  ngen_mustBeExistingDirectory(o.destination);
  o.name = local_field(opts, 'name', '');
  ngen_mustBeValidName(o.name);
  o.kind = lower(local_field(opts, 'kind', 'macro'));
  ngen_mustBeKind(o.kind);
  o.version = local_default(local_field(opts, 'version', ''), '1.0.0');
  ngen_mustBeVersion(o.version);
  o.title = local_default(local_field(opts, 'title', ''), o.name);
  o.summary = local_default(local_field(opts, 'summary', ''), o.title);
  % Prefill Nelson / License / Author from the persistent ngen configuration
  % when the caller left them empty. ngen_config_default returns the historical
  % fallback unchanged when the configuration is unset, so an unconfigured
  % scaffold stays byte-identical.
  o.nelson = local_default(local_field(opts, 'nelson', ''), ngen_config_default('Nelson', '>=2.0.0'));
  o.license = local_default(local_field(opts, 'license', ''), ngen_config_default('License', 'MIT'));
  ngen_mustBeSpdxLicense(o.license);
  o.author = local_default(local_field(opts, 'author', ''), ngen_config_default('Author', ''));
  o.platforms = local_as_list(local_field(opts, 'platforms', {}));
  if isempty(o.platforms)
    o.platforms = {'all'};
  end
  o.keywords = local_as_list(local_field(opts, 'keywords', {}));
  o.dependencies = local_as_deps(local_field(opts, 'dependencies', struct()));
  o.force = logical(local_field(opts, 'force', false));
  o.i18n = logical(local_field(opts, 'i18n', false));
end
%=============================================================================
function value = local_field(s, name, default_value)
  if isfield(s, name) && ~isempty(s.(name))
    value = s.(name);
  else
    value = default_value;
  end
end
%=============================================================================
function value = local_default(value, default_value)
  if isempty(value)
    value = default_value;
  end
  value = char(value);
end
%=============================================================================
function list = local_as_list(value)
  if ischar(value) || isstring(value)
    parts = strsplit(char(value), ',');
    list = {};
    for k = 1:numel(parts)
      item = strtrim(parts{k});
      if ~isempty(item)
        list{end + 1} = item;
      end
    end
  elseif iscell(value)
    list = {};
    for k = 1:numel(value)
      item = strtrim(char(value{k}));
      if ~isempty(item)
        list{end + 1} = item;
      end
    end
  else
    list = {};
  end
end
%=============================================================================
function deps = local_as_deps(value)
  if isstruct(value)
    deps = value;
    return
  end
  deps = struct();
  parts = strsplit(char(value), ',');
  for k = 1:numel(parts)
    item = strtrim(parts{k});
    if isempty(item)
      continue
    end
    pos = strfind(item, '=');
    if isempty(pos)
      name = item;
      constraint = '*';
    else
      name = strtrim(item(1:pos(1) - 1));
      constraint = strtrim(item(pos(1) + 1:end));
    end
    if ~isempty(name) && isvarname(name)
      deps.(name) = constraint;
    end
  end
end
%=============================================================================
