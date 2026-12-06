%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% s = ngen.config()                       return the whole configuration struct
% v = ngen.config('get', KEY)             return one value ('' when unset)
%     ngen.config('set', KEY, VALUE)      set one value and persist it
%     ngen.config('reset')                remove every stored value
%
%   Persistent user preferences for ngen, stored as a small JSON file under the
%   Nelson preferences directory (prefdir()/ngen_config.json). Every access is
%   guarded, so a missing or corrupt file is treated as empty and never throws.
%
%   These preferences PREFILL the scaffolding verbs (ngen.module, ngen.coremodule,
%   ngen.newmodule, ngen.extension, ngen.wrap, ngen.addmacro): a configured value
%   fills an option the caller left unset. When a key is unset the historical
%   hard-coded default stands and the generated output is byte-identical.
%
%   Known keys:
%     Author    default author line for module.json / file headers.
%     License   default SPDX license id.
%     Nelson    default required Nelson version range (e.g. '>=2.0.0').
%     Kind      default module kind ('macro' or 'builtin').
%     Registry  default package registry URL used when publishing.
function varargout = config(varargin)
  if nargin == 0
    s = ngen_config_read();
    if nargout > 0
      varargout{1} = s;
    else
      ngen_config_print(s);
    end
    return
  end
  op = varargin{1};
  if ~(ischar(op) || (isStringScalar(op)))
    error('ngen:invalidArgumentNgenConfigFirstArgument', 'ngen.config: the first argument must be ''get'', ''set'' or ''reset''.');
  end
  op = lower(char(op));
  switch op
    case 'get'
      if nargin ~= 2
        error('ngen:tooManyInputsNgenConfigGetKey', 'ngen.config(''get'', KEY): a single key is expected.');
      end
      key = ngen_config_check_key(varargin{2});
      s = ngen_config_read();
      if isfield(s, key)
        value = char(s.(key));
      else
        value = '';
      end
      varargout{1} = value;
    case 'set'
      if nargin ~= 3
        error('ngen:notEnoughInputs', 'ngen.config(''set'', KEY, VALUE): a key and a value are expected.');
      end
      key = ngen_config_check_key(varargin{2});
      value = varargin{3};
      if ~(ischar(value) || isStringScalar(value))
        error('ngen:invalidArgumentNgenConfigSetKey', 'ngen.config(''set'', KEY, VALUE): VALUE must be a character vector.');
      end
      value = char(value);
      s = ngen_config_read();
      if isempty(value)
        if isfield(s, key)
          s = rmfield(s, key);
        end
      else
        s.(key) = value;
      end
      ngen_config_write(s);
      if nargout > 0
        varargout{1} = value;
      end
    case 'reset'
      if nargin ~= 1
        error('ngen:tooManyInputsNgenConfigResetNo', 'ngen.config(''reset''): no further argument is expected.');
      end
      ngen_config_write(struct());
      if nargout > 0
        varargout{1} = struct();
      end
    otherwise
      error('ngen:invalidArgumentNgenConfigFirstArgument', 'ngen.config: the first argument must be ''get'', ''set'' or ''reset''.');
  end
end
%=============================================================================
function key = ngen_config_check_key(raw)
  if ~(ischar(raw) || isStringScalar(raw))
    error('ngen:invalidArgumentNgenConfigKeyCharacter', 'ngen.config: KEY must be a character vector.');
  end
  key = char(raw);
  known = ngen_config_known_keys();
  match = '';
  for k = 1:numel(known)
    if strcmpi(key, known{k})
      match = known{k};
      break
    end
  end
  if isempty(match)
    error('ngen:unknownConfigKey', '%s %s', sprintf(_('ngen.config: unknown key ''%s''.'), key), sprintf(_('Known keys: %s.'), strjoin(known, ', ')));
  end
  key = match;
end
%=============================================================================
function ngen_config_print(s)
  known = ngen_config_known_keys();
  width = 0;
  for k = 1:numel(known)
    width = max(width, length(known{k}));
  end
  fprintf('%s\n', ['ngen.config: ', ngen_config_path()]);
  for k = 1:numel(known)
    key = known{k};
    pad = repmat(' ', 1, width - length(key));
    if isfield(s, key) && ~isempty(s.(key))
      value = char(s.(key));
    else
      value = '-';
    end
    fprintf('  %s%s : %s\n', key, pad, value);
  end
end
%=============================================================================
