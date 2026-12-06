%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% result = ngen.juliawrap(TARGET)
% result = ngen.juliawrap(TARGET, 'Name', NAME, 'Dest', DIR, ...)
%   Wrap a Julia callable as a self-contained Nelson function that calls it
%   through Nelson's julia_engine (jlrun / jlenv). TARGET names the callable as
%   'Module.function' (the module may be dotted, e.g. 'LinearAlgebra.norm', or
%   'Base' for a Base function like 'Base.sqrt'); ngen generates a thin '.m'
%   wrapper that imports the module, forwards the arguments and marshals the
%   result back to a native Nelson value.
%
%   This is the Julia twin of ngen.pywrap: julia_engine exposes a callable API
%   (jlrun / jlrunfile / jlenv) comparable to python_engine (pyrun / pyrunfile /
%   pyenv), so the two verbs are symmetric.
%
%   The generated wrapper is INDEPENDENT of ngen (it embeds its own marshalling
%   and jlenv check) and needs only a configured julia_engine at run time. The
%   GENERATION needs no Julia (it is pure text), so 'DryRun' and even a normal
%   generate run offline; the wrapper checks jlenv at its first call.
%
%   Marshalling scope (in and out): real numeric SCALARS and VECTORS and char
%   row strings. jlrun already returns a Julia scalar as a native Nelson number
%   and a Julia String as char; a Julia array comes back as a 'jl' handle that
%   the wrapper converts with double(). OUT OF SCOPE (documented, not faked):
%   keyword arguments, N-D arrays, tuples / dictionaries / named tuples and
%   arbitrary Julia objects (returned unchanged as a 'jl' handle).
%
%   Options:
%     'Name'    (char) the Nelson function name; default = the function segment
%               of TARGET, sanitized to a valid identifier.
%     'Dest'    (char) an existing directory the '.m' is written in; default
%               tempdir().
%     'Nargin'  (numeric) when a non-negative scalar, validate exactly that many
%               inputs (narginchk); default [] = variadic.
%     'Force'   (logical, default false) overwrite an existing wrapper file.
%     'DryRun'  (logical, default false) plan only; write nothing.
%     'Author' / 'License' / 'Description' / 'Version'  file-header metadata.
%
%   Returns a struct RESULT with fields: target ('Module.function'), module,
%   function, name, file, dryRun, julia (a status struct: available / executable
%   / version), summary and tryIt.
function varargout = juliawrap(TARGET, opts)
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
    error('ngen:invalidTargetNgenJuliawrapTargetNon', 'ngen.juliawrap: TARGET must be a non-empty ''Module.function'' string.');
  end
  [jlModule, jlFunction] = ngen_juliawrap_split_target(target);

  name = char(opts.Name);
  if isempty(name)
    name = ngen_juliawrap_sanitize_name(jlFunction);
  end
  ngen_mustBeValidName(name);

  dest = ngen_juliawrap_resolve_dest(char(opts.Dest));
  dryRun = logical(opts.DryRun);
  force = logical(opts.Force);
  meta = ngen_meta_from_opts(opts);

  file = ngen_fwd_slash([dest, '/', name, '.m']);

  result = struct();
  result.target = [jlModule, '.', jlFunction];
  result.module = jlModule;
  result.function = jlFunction;
  result.name = name;
  result.file = file;
  result.dryRun = dryRun;
  result.julia = ngen_julia_status();
  result.summary = {};
  result.tryIt = sprintf('y = %s(...)', name);

  if ~dryRun
    if isfile(file) && ~force
      error('ngen:targetAlreadyExistsNgenJuliawrapSAlready', 'ngen.juliawrap: "%s" already exists; pass ''Force'', true to overwrite.', file);
    end
    lines = ngen_juliawrap_emit(name, jlModule, jlFunction, opts.Nargin, meta);
    filewrite(file, lines);
  end

  result.summary = ngen_juliawrap_summary(result);
  if nargout > 0
    varargout{1} = result;
  end
end
%=============================================================================
% Split 'Module.function' on the LAST dot. A missing dot is an error.
function [jlModule, jlFunction] = ngen_juliawrap_split_target(target)
  dot = strfind(target, '.');
  if isempty(dot)
    error('ngen:invalidTargetNgenJuliawrapTargetModule', 'ngen.juliawrap: TARGET must be ''Module.function'' (e.g. ''Base.sqrt''); got "%s".', target);
  end
  last = dot(end);
  jlModule = strtrim(target(1:last - 1));
  jlFunction = strtrim(target(last + 1:end));
  if isempty(jlModule) || isempty(jlFunction)
    error('ngen:invalidTargetNgenJuliawrapTargetModule', 'ngen.juliawrap: TARGET must be ''Module.function'' (e.g. ''Base.sqrt''); got "%s".', target);
  end
  if ~ngen_juliawrap_is_dotted_identifier(jlModule) || ~isvarname(jlFunction)
    error('ngen:invalidTargetNgenJuliawrapTargetS', 'ngen.juliawrap: TARGET "%s" is not a valid ''Module.function'' (module a dotted identifier, function an identifier).', target);
  end
end
%=============================================================================
function tf = ngen_juliawrap_is_dotted_identifier(s)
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
function name = ngen_juliawrap_sanitize_name(stem)
  name = regexprep(char(stem), '[^A-Za-z0-9_]', '_');
  if isempty(name) || isempty(regexp(name(1), '[A-Za-z_]', 'once'))
    name = ['jl_', name];
  end
end
%=============================================================================
function dest = ngen_juliawrap_resolve_dest(explicit)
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
function lines = ngen_juliawrap_summary(result)
  lines = {};
  if result.dryRun
    lines{end + 1} = sprintf('ngen.juliawrap: [DryRun] planned wrapper "%s" for %s', ...
      result.name, result.target);
  else
    lines{end + 1} = sprintf('ngen.juliawrap: wrapper "%s" ready for %s', result.name, result.target);
    lines{end + 1} = sprintf('  file: %s', result.file);
  end
  if result.julia.available
    lines{end + 1} = sprintf('  julia: %s (%s)', result.julia.version, result.julia.executable);
  else
    lines{end + 1} = '  julia: not configured yet - the wrapper checks jlenv at first call.';
  end
  lines{end + 1} = sprintf('  try it: addpath(''%s''); %s', fileparts(result.file), result.tryIt);
  for k = 1:numel(lines)
    fprintf('%s\n', lines{k});
  end
end
%=============================================================================
