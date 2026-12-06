%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% result = ngen.pywrap(TARGET)
% result = ngen.pywrap(TARGET, 'Name', NAME, 'Dest', DIR, ...)
%   Wrap a Python callable as a self-contained Nelson function that calls it
%   through Nelson's python_engine (pyrun / pyenv). TARGET names the callable as
%   'module.function' (the module may be dotted, e.g. 'numpy.linalg.norm'); ngen
%   generates a thin '.m' wrapper that imports the module, forwards the arguments
%   and marshals the result back to a native Nelson value.
%
%   The generated wrapper is INDEPENDENT of ngen: it embeds its own marshalling
%   (no ngen call at run time) and only needs a configured python_engine. The
%   GENERATION itself needs no Python (it is pure text), so 'DryRun' and even a
%   normal generate run offline; the wrapper checks pyenv at its first call.
%
%   Marshalling scope (in and out): real numeric SCALARS and VECTORS, char row
%   strings, and logical scalars/vectors. On return, a Python str becomes a char
%   row, a Python list/tuple of numbers a double row vector, a Python int/float a
%   double, a Python bool a logical, bytes a char row and None an empty []. An
%   arbitrary Python object that is none of these is returned unchanged as a
%   'py.*' handle (documented out of scope, not an error).
%
%   OUT OF SCOPE (documented, not faked): keyword arguments, callbacks / function
%   arguments, N-D arrays, nested / heterogeneous containers, dictionaries and
%   arbitrary Python objects as first-class values.
%
%   Options:
%     'Name'        (char) the Nelson function name; default = the function
%                   segment of TARGET, sanitized to a valid identifier.
%     'Dest'        (char) an existing directory the '.m' is written in; default
%                   tempdir().
%     'Nargin'      (numeric) when a non-negative scalar, the wrapper validates it
%                   receives exactly that many inputs (narginchk); default [] =
%                   variadic (zero or more).
%     'Force'       (logical, default false) overwrite an existing wrapper file.
%     'DryRun'      (logical, default false) plan only; write nothing.
%     'Author' / 'License' / 'Description' / 'Version'  file-header metadata.
%
%   Returns a struct RESULT with fields:
%     .target     the resolved 'module.function' target.
%     .module     the Python module part.
%     .function   the Python function part.
%     .name       the generated Nelson function name.
%     .file       the generated '.m' path (or the planned path on DryRun).
%     .dryRun     true on a DryRun.
%     .python     the ngen_python_status() struct (available / executable /
%                 version) captured at generation time (advisory only).
%     .summary    the printed "what you got / try it" lines (cellstr).
%     .tryIt      a one-line "try it" hint.
function varargout = pywrap(TARGET, opts)
  arguments
    TARGET {ngen_mustBeTextScalar}
    opts.Name {ngen_mustBeOptionalName} = ''
    opts.Dest {ngen_mustBeTextScalar} = ''
    opts.Nargin {ngen_mustBeOptionalNonNegativeScalar} = []
    opts.Force (1,1) {mustBeNumericOrLogical} = false
    opts.DryRun (1,1) {mustBeNumericOrLogical} = false
    opts.Author {ngen_mustBeMetaText} = ''
    opts.License {ngen_mustBeSpdxLicense} = ''
    opts.Description {ngen_mustBeMetaText} = ''
    opts.Version {ngen_mustBeVersion} = ''
  end
  target = strtrim(char(TARGET));
  if isempty(target)
    error('ngen:invalidTargetNgenPywrapTargetNon', 'ngen.pywrap: TARGET must be a non-empty ''module.function'' string.');
  end
  [pyModule, pyFunction] = ngen_pywrap_split_target(target);

  name = char(opts.Name);
  if isempty(name)
    name = ngen_pywrap_sanitize_name(pyFunction);
  end
  ngen_mustBeValidName(name);

  dest = ngen_pywrap_resolve_dest(char(opts.Dest));
  dryRun = logical(opts.DryRun);
  force = logical(opts.Force);
  meta = ngen_meta_from_opts(opts);

  file = ngen_fwd_slash([dest, '/', name, '.m']);

  result = struct();
  result.target = [pyModule, '.', pyFunction];
  result.module = pyModule;
  result.function = pyFunction;
  result.name = name;
  result.file = file;
  result.dryRun = dryRun;
  result.python = ngen_python_status();
  result.summary = {};
  result.tryIt = sprintf('y = %s(...)', name);

  if ~dryRun
    if isfile(file) && ~force
      error('ngen:targetAlreadyExistsNgenPywrapSAlready', 'ngen.pywrap: "%s" already exists; pass ''Force'', true to overwrite.', file);
    end
    lines = ngen_pywrap_emit(name, pyModule, pyFunction, opts.Nargin, meta);
    filewrite(file, lines);
  end

  result.summary = ngen_pywrap_summary(result);
  if nargout > 0
    varargout{1} = result;
  end
end
%=============================================================================
% Split 'module.function' on the LAST dot: everything before is the (possibly
% dotted) module, the last segment is the function. A missing dot is an error.
function [pyModule, pyFunction] = ngen_pywrap_split_target(target)
  dot = strfind(target, '.');
  if isempty(dot)
    error('ngen:invalidTargetNgenPywrapTargetModule', 'ngen.pywrap: TARGET must be ''module.function'' (e.g. ''math.sqrt''); got "%s".', target);
  end
  last = dot(end);
  pyModule = strtrim(target(1:last - 1));
  pyFunction = strtrim(target(last + 1:end));
  if isempty(pyModule) || isempty(pyFunction)
    error('ngen:invalidTargetNgenPywrapTargetModule', 'ngen.pywrap: TARGET must be ''module.function'' (e.g. ''math.sqrt''); got "%s".', target);
  end
  if ~ngen_pywrap_is_dotted_identifier(pyModule) || ~isvarname(pyFunction)
    error('ngen:invalidTargetNgenPywrapTargetS', 'ngen.pywrap: TARGET "%s" is not a valid ''module.function'' (module a dotted identifier, function an identifier).', target);
  end
end
%=============================================================================
% True when S is a dotted chain of identifiers ('a', 'a.b', 'a.b.c').
function tf = ngen_pywrap_is_dotted_identifier(s)
  tf = false;
  parts = strsplit(s, '.');
  for k = 1:numel(parts)
    if ~isvarname(parts{k})
      return
    end
  end
  tf = true;
end
%=============================================================================
% Turn an arbitrary function segment into a valid Nelson identifier.
function name = ngen_pywrap_sanitize_name(stem)
  name = regexprep(char(stem), '[^A-Za-z0-9_]', '_');
  if isempty(name) || isempty(regexp(name(1), '[A-Za-z_]', 'once'))
    name = ['py_', name];
  end
end
%=============================================================================
% Resolve the destination: an explicit existing directory wins; default tempdir().
function dest = ngen_pywrap_resolve_dest(explicit)
  if isempty(explicit)
    dest = ngen_fwd_slash(tempdir());
    return
  end
  if ~isdir(explicit)
    error('ngen:existingDirectoryExpected', 'an existing directory expected.');
  end
  dest = ngen_fwd_slash(explicit);
end
%=============================================================================
% Print (and return) a concise "what you got / try it" summary.
function lines = ngen_pywrap_summary(result)
  lines = {};
  if result.dryRun
    lines{end + 1} = sprintf('ngen.pywrap: [DryRun] planned wrapper "%s" for %s', ...
      result.name, result.target);
  else
    lines{end + 1} = sprintf('ngen.pywrap: wrapper "%s" ready for %s', result.name, result.target);
    lines{end + 1} = sprintf('  file: %s', result.file);
  end
  if result.python.available
    lines{end + 1} = sprintf('  python: %s (%s)', result.python.version, result.python.executable);
  else
    lines{end + 1} = '  python: not configured yet - the wrapper checks pyenv at first call.';
  end
  lines{end + 1} = sprintf('  try it: addpath(''%s''); %s', fileparts(result.file), result.tryIt);
  for k = 1:numel(lines)
    fprintf('%s\n', lines{k});
  end
end
%=============================================================================
