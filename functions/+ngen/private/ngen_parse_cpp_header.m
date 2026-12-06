%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% [classes, ok, msg] = ngen_parse_cpp_header(HEADERPATH, INCLUDEDIRS)
%   Parse the C++ header HEADERPATH with the bundled clang.cindex script and
%   return the public class/struct definitions it declares. ngen stays pure-.m:
%   this helper only orchestrates the Python through pyrunfile and reads back the
%   JSON the bundled ngen_cppparse.py wrote. INCLUDEDIRS (cellstr) is turned into
%   clang -I arguments so the header's own #includes resolve.
%
%   Returns:
%     classes  a struct array (one per class) with fields name, namespace, ctors,
%              methods, has_destructor, dtor_public (see ngen_cppparse.py); [] on
%              failure.
%     ok       true when clang parsed the header (no fatal diagnostics).
%     msg      a human-readable status line (a parse-error reason on failure).
function [classes, ok, msg] = ngen_parse_cpp_header(HEADERPATH, INCLUDEDIRS)
  classes = [];
  ok = false;
  msg = '';
  if nargin < 2 || isempty(INCLUDEDIRS)
    INCLUDEDIRS = {};
  end

  thisDir = fileparts(mfilename('fullpathext'));
  scriptPath = [thisDir, '/ngen_cppparse.py'];
  if ~isfile(scriptPath)
    msg = 'bundled ngen_cppparse.py not found.';
    return
  end

  workDir = [tempdir(), 'ngen_cpp_', createGUID()];
  mkdir(workDir);
  outPath = [workDir, '/ngen_cppparse_out.json'];
  cleanup = onCleanup(@() ngen_cpp_rmdir_quiet(workDir));

  % Extra clang args = the -I include directories, forward-slashed, as a JSON
  % list the bundled script decodes (paths cross the .m -> Python boundary intact).
  args = {};
  for k = 1:numel(INCLUDEDIRS)
    inc = ngen_fwd_slash(char(INCLUDEDIRS{k}));
    if ~isempty(inc)
      args{end + 1} = ['-I', inc];
    end
  end
  argsJson = jsonencode(args);

  try
    pyrunfile(scriptPath, 'ngen_src', ngen_fwd_slash(char(HEADERPATH)), ...
      'ngen_out', outPath, 'ngen_args', argsJson);
  catch ex
    msg = ['pyrunfile failed: ', ex.message];
    return
  end
  if ~isfile(outPath)
    msg = 'the clang backend produced no output.';
    return
  end
  try
    res = jsondecode(fileread(outPath));
  catch ex
    msg = ['could not read the clang backend output: ', ex.message];
    return
  end
  if ~isfield(res, 'ok') || ~res.ok
    if isfield(res, 'error')
      msg = ['clang could not parse the header: ', char(res.error)];
    else
      msg = 'clang could not parse the header.';
    end
    return
  end
  classes = ngen_cpp_classes_of(res);
  ok = true;
  msg = 'parsed with clang.cindex.';
end
%=============================================================================
% Normalize the 'classes' payload (jsondecode gives a struct array, a scalar
% struct, or []) into a struct array of scalar class records.
function c = ngen_cpp_classes_of(res)
  c = ngen_empty_class_array();
  if ~isfield(res, 'classes') || isempty(res.classes)
    return
  end
  x = res.classes;
  if iscell(x)
    for k = 1:numel(x)
      c(end + 1) = ngen_normalize_class(x{k});
    end
  elseif isstruct(x)
    for k = 1:numel(x)
      c(end + 1) = ngen_normalize_class(x(k));
    end
  end
end
%=============================================================================
function a = ngen_empty_class_array()
  a = struct('name', {}, 'namespace', {}, 'ctors', {}, 'methods', {}, ...
    'has_destructor', {}, 'dtor_public', {}, 'bases', {}, 'base_error', {});
end
%=============================================================================
% Coerce one decoded class record to the canonical scalar-struct shape.
function s = ngen_normalize_class(r)
  s = struct();
  s.name = ngen_field_char(r, 'name');
  s.namespace = ngen_field_char(r, 'namespace');
  s.ctors = ngen_field_cell(r, 'ctors');
  s.methods = ngen_field_cell(r, 'methods');
  if isfield(r, 'has_destructor')
    s.has_destructor = logical(r.has_destructor);
  else
    s.has_destructor = false;
  end
  if isfield(r, 'dtor_public')
    s.dtor_public = logical(r.dtor_public);
  else
    s.dtor_public = false;
  end
  s.bases = ngen_field_names(r, 'bases');
  s.base_error = ngen_field_char(r, 'base_error');
end
%=============================================================================
% Return field NAME as a cellstr (a JSON list of strings decodes to a cellstr, a
% single string, or []).
function c = ngen_field_names(r, name)
  c = {};
  if ~isfield(r, name) || isempty(r.(name))
    return
  end
  x = r.(name);
  if iscell(x)
    for k = 1:numel(x)
      c{end + 1} = char(x{k});
    end
  else
    c{end + 1} = char(x);
  end
end
%=============================================================================
function v = ngen_field_char(r, name)
  if isfield(r, name)
    v = char(r.(name));
  else
    v = '';
  end
end
%=============================================================================
% Return field NAME as a cell array of scalar structs (jsondecode of a JSON list
% of objects gives a struct array, a scalar struct or []).
function c = ngen_field_cell(r, name)
  c = {};
  if ~isfield(r, name) || isempty(r.(name))
    return
  end
  x = r.(name);
  if iscell(x)
    c = x;
  elseif isstruct(x)
    c = num2cell(x);
  else
    c = {x};
  end
end
%=============================================================================
function ngen_cpp_rmdir_quiet(d)
  if isdir(d)
    try
      rmdir(d, 's');
    catch
    end
  end
end
%=============================================================================
