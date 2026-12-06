%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% dir = ngen_load_directives(DIRECTIVES)
%   Normalize a Directives source - the SWIG '.i' analog - into a canonical
%   struct. DIRECTIVES is [] / '' (none), a struct, or a char/string path to a
%   JSON file. Every block is optional. The canonical result has fields:
%
%     rename        struct: field <C function name> -> NELSON_NAME (char).
%     ignore        cellstr of C function names to skip.
%     mode          struct: field <C function name> -> struct(param -> MODE char).
%     dimensions    struct: field <C function name> -> struct(param -> dimspec).
%     calling       struct: field <C function name> -> 'byref' | 'byval'.
%     typemapStruct scalar struct: type-name -> ngen TYPE / marker (inline
%                   typemap; merged with the explicit 'Typemap' option by the
%                   caller, the explicit option winning a key clash).
%     namespace     char, '' when unset.
%     module        char, '' when unset.
%     hasNamespace  logical, true when a 'namespace' key was present.
%     hasModule     logical, true when a 'module' key was present.
%
%   Only the container shape is normalized here; whether a referenced function or
%   parameter exists is checked (and warned about) at apply time.
function dir = ngen_load_directives(DIRECTIVES)
  dir = struct('rename', struct(), 'ignore', {{}}, 'mode', struct(), ...
    'dimensions', struct(), 'calling', struct(), 'typemapStruct', struct(), ...
    'namespace', '', 'module', '', 'hasNamespace', false, 'hasModule', false);
  s = ngen_directives_to_struct(DIRECTIVES);
  if isempty(fieldnames(s))
    return
  end
  if isfield(s, 'rename')
    dir.rename = ngen_expect_struct(s.rename, 'rename');
  end
  if isfield(s, 'ignore')
    dir.ignore = ngen_as_cellstr(s.ignore);
  end
  if isfield(s, 'mode')
    dir.mode = ngen_expect_struct(s.mode, 'mode');
  end
  if isfield(s, 'dimensions')
    dir.dimensions = ngen_expect_struct(s.dimensions, 'dimensions');
  end
  if isfield(s, 'calling')
    dir.calling = ngen_expect_struct(s.calling, 'calling');
  end
  if isfield(s, 'typemap')
    dir.typemapStruct = ngen_expect_struct(s.typemap, 'typemap');
  end
  if isfield(s, 'namespace')
    dir.namespace = char(s.namespace);
    dir.hasNamespace = true;
  end
  if isfield(s, 'module')
    dir.module = char(s.module);
    dir.hasModule = true;
  end
end
%=============================================================================
function s = ngen_directives_to_struct(DIRECTIVES)
  s = struct();
  if isempty(DIRECTIVES) && ~isstruct(DIRECTIVES)
    return
  end
  if isstruct(DIRECTIVES)
    if isscalar(DIRECTIVES)
      s = DIRECTIVES;
    elseif isempty(DIRECTIVES)
      s = struct();
    else
      error('ngen:invalidDirectiveDirectivesStructScalar', 'a Directives struct must be scalar.');
    end
    return
  end
  if ischar(DIRECTIVES) || isStringScalar(DIRECTIVES)
    p = char(DIRECTIVES);
    if ~isfile(p)
      error('ngen:existingFileExpectedDirectivesJsonFileNot', 'Directives JSON file not found: %s', p);
    end
    decoded = jsondecode(p, '-file');
    if ~isstruct(decoded) || ~isscalar(decoded)
      error('ngen:invalidDirectiveDirectivesJsonFileDecode', 'a Directives JSON file must decode to a single object.');
    end
    s = decoded;
    return
  end
  error('ngen:invalidDirectiveDirectivesStructPathJson', 'Directives must be a struct or a path to a JSON file.');
end
%=============================================================================
function out = ngen_expect_struct(v, blockName)
  if isstruct(v) && isscalar(v)
    out = v;
    return
  end
  if isstruct(v) && isempty(v)
    out = struct();
    return
  end
  error('ngen:invalidDirectiveDirectiveBlockSObject', 'directive block ''%s'' must be an object.', blockName);
end
%=============================================================================
