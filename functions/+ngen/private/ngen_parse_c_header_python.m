%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% [pyres, ok, msg] = ngen_parse_c_header_python(DECLS)
%   Parse the directive-free C declarations DECLS (a cellstr, as produced by the
%   .m front end ngen_parse_c_header - comments, preprocessor directives, storage
%   and calling-convention wrappers already stripped) with the bundled pycparser
%   script, for the ngen.fromheader python backend. ngen stays pure-.m: this
%   helper only writes a temp translation unit, orchestrates the Python via
%   pyrunfile, and reads back the JSON the bundled ngen_pycparse.py wrote.
%
%   A small stdint / stddef prelude is prepended so pycparser (which does not
%   preprocess) knows the fixed-width and platform typedef names that came from a
%   now-stripped #include; the header's own typedefs travel in DECLS and are seen
%   by pycparser directly.
%
%   Returns:
%     pyres  struct with fields functions / typedefs / records / enums (see
%            ngen_pycparse.py) on success; [] on failure.
%     ok     true when pycparser parsed the translation unit.
%     msg    a human-readable status line (a parse-error reason on failure).
function [pyres, ok, msg] = ngen_parse_c_header_python(DECLS)
  pyres = [];
  ok = false;
  msg = '';

  thisDir = fileparts(mfilename('fullpathext'));
  scriptPath = [thisDir, '/ngen_pycparse.py'];
  if ~isfile(scriptPath)
    msg = 'bundled ngen_pycparse.py not found.';
    return
  end

  tu = ngen_build_translation_unit(DECLS);
  workDir = [tempdir(), 'ngen_py_', createGUID()];
  mkdir(workDir);
  srcPath = [workDir, '/ngen_pyparse_in.c'];
  outPath = [workDir, '/ngen_pyparse_out.json'];
  cleanup = onCleanup(@() ngen_rmdir_quiet(workDir));
  filewrite(srcPath, tu, 'unix');

  % Robust orchestration: inject the paths as variables (env vars are stale once
  % the interpreter is loaded), let the script write the JSON, read it back.
  try
    pyrunfile(scriptPath, 'ngen_src', srcPath, 'ngen_out', outPath);
  catch ex
    msg = ['pyrunfile failed: ', ex.message];
    return
  end
  if ~isfile(outPath)
    msg = 'the python backend produced no output.';
    return
  end
  try
    pyres = jsondecode(fileread(outPath));
  catch ex
    msg = ['could not read the python backend output: ', ex.message];
    return
  end
  if ~isfield(pyres, 'ok') || ~pyres.ok
    if isfield(pyres, 'error')
      msg = ['pycparser could not parse the header: ', char(pyres.error)];
    else
      msg = 'pycparser could not parse the header.';
    end
    pyres = [];
    return
  end
  ok = true;
  msg = 'parsed with pycparser.';
end
%=============================================================================
% Assemble a self-contained, directive-free translation unit pycparser can parse:
% a fixed-width / platform typedef prelude (the header's stripped #includes) plus
% the header's own declarations rejoined on top-level ';'.
function tu = ngen_build_translation_unit(decls)
  prelude = { ...
    'typedef signed char int8_t;', ...
    'typedef short int16_t;', ...
    'typedef int int32_t;', ...
    'typedef long long int64_t;', ...
    'typedef unsigned char uint8_t;', ...
    'typedef unsigned short uint16_t;', ...
    'typedef unsigned int uint32_t;', ...
    'typedef unsigned long long uint64_t;', ...
    'typedef unsigned long size_t;', ...
    'typedef long ssize_t;', ...
    'typedef long ptrdiff_t;', ...
    'typedef long intptr_t;', ...
    'typedef unsigned long uintptr_t;', ...
    'typedef long long intmax_t;', ...
    'typedef unsigned long long uintmax_t;', ...
    'typedef _Bool bool;' };
  parts = {};
  for k = 1:numel(prelude)
    parts{end + 1} = prelude{k};
  end
  for k = 1:numel(decls)
    d = strtrim(decls{k});
    if isempty(d)
      continue;
    end
    parts{end + 1} = [d, ';'];
  end
  tu = strjoin(parts, sprintf('\n'));
end
%=============================================================================
function ngen_rmdir_quiet(d)
  if isdir(d)
    try
      rmdir(d, 's');
    catch
    end
  end
end
%=============================================================================
