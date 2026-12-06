%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen_wire_internal_module(NELSON_ROOT, NAME, isCore, isBuiltin)
%   Wire an internal module NAME into the Nelson build by editing the four
%   authoritative build files, idempotently and anchor-verified:
%     1. modules/CMakeLists.txt      (_core_modules or _optional_modules_upper)
%     2. CMake/OptionsConfig.cmake   (_options_modules, optional modules only)
%     3. modules/modules.m.in        ({'name', ...} registry entry)
%     4. modules/modules.iss         (#include "name/module.iss")
%   Each insertion checks its anchor block exists (else errors
%   ngen:wiringAnchorNotFound naming the file) and is skipped if NAME is
%   already present (idempotent). isBuiltin is currently unused by the CMake
%   wiring (the module CMakeLists.txt selects the target kind) but is accepted
%   for forward compatibility.
function ngen_wire_internal_module(NELSON_ROOT, NAME, isCore, isBuiltin)
  cmakeFile = [NELSON_ROOT, '/modules/CMakeLists.txt'];
  optFile = [NELSON_ROOT, '/CMake/OptionsConfig.cmake'];
  modulesMFile = [NELSON_ROOT, '/modules/modules.m.in'];
  modulesIssFile = [NELSON_ROOT, '/modules/modules.iss'];
  NAME_UPPER = upper(NAME);
  % 1. modules/CMakeLists.txt
  if isCore
    ngen_wire_cmake_attached_list(cmakeFile, 'set(_core_modules', NAME);
  else
    ngen_wire_cmake_attached_list(cmakeFile, 'set(_optional_modules_upper', NAME_UPPER);
  end
  % 2. CMake/OptionsConfig.cmake (optional modules only; core modules are not
  % listed there).
  if ~isCore
    ngen_wire_own_line_closer_list(optFile, 'set(_options_modules', ')', NAME_UPPER);
  end
  % 3. modules/modules.m.in
  if isCore
    entry = ['{''', NAME, ''', true};'];
  else
    entry = ['{''', NAME, ''', @WITH_', NAME_UPPER, '_MODULE@};'];
  end
  ngen_wire_modules_m(modulesMFile, NAME, entry);
  % 4. modules/modules.iss
  ngen_wire_modules_iss(modulesIssFile, NAME);
end
%=============================================================================
% Insert an entry into a CMake list whose closing ")" is attached to the last
% entry, e.g.:  set(_core_modules\n    a\n    b\n    render_web)
function ngen_wire_cmake_attached_list(file, anchor, entryName)
  [lines, i] = ngen_find_anchor(file, anchor);
  % Find the terminating line (first line at/after the anchor ending with ")").
  j = 0;
  for k = i:numel(lines)
    if ~isempty(regexp(lines{k}, '\)\s*$', 'once'))
      j = k;
      break;
    end
  end
  if j == 0
    ngen_anchor_error(file);
  end
  % Idempotency: entry already present in the block?
  for k = i:j
    t = strtrim(regexprep(lines{k}, '\)+\s*$', ''));
    if strcmp(t, entryName)
      return;
    end
  end
  indent = ngen_indent_of(lines, i);
  lines{j} = regexprep(lines{j}, '\)\s*$', '');
  newLine = [indent, entryName, ')'];
  lines = [lines(1:j), {newLine}, lines(j + 1:end)];
  ngen_lines_to_file(lines, file);
end
%=============================================================================
% Insert an entry into a list whose closing token sits on its own line, e.g.:
%   set(_options_modules\n  MEX\n  ...\n  JULIA_ENGINE\n)
function ngen_wire_own_line_closer_list(file, anchor, closer, entryName)
  [lines, i] = ngen_find_anchor(file, anchor);
  j = 0;
  for k = i + 1:numel(lines)
    if strcmp(strtrim(lines{k}), closer)
      j = k;
      break;
    end
  end
  if j == 0
    ngen_anchor_error(file);
  end
  for k = i:j - 1
    if strcmp(strtrim(lines{k}), entryName)
      return;
    end
  end
  indent = ngen_indent_of(lines, i);
  newLine = [indent, entryName];
  lines = [lines(1:j - 1), {newLine}, lines(j:end)];
  ngen_lines_to_file(lines, file);
end
%=============================================================================
% Insert a {'name', ...}; entry into modules.m.in, before the closing "};".
function ngen_wire_modules_m(file, name, entry)
  [lines, i] = ngen_find_anchor(file, 'modules_list = {');
  j = 0;
  for k = i + 1:numel(lines)
    if strcmp(strtrim(lines{k}), '};')
      j = k;
      break;
    end
  end
  if j == 0
    ngen_anchor_error(file);
  end
  pattern = ['{\s*''', name, '''\s*,'];
  for k = i:j - 1
    if ~isempty(regexp(lines{k}, pattern, 'once'))
      return;
    end
  end
  lines = [lines(1:j - 1), {entry}, lines(j:end)];
  ngen_lines_to_file(lines, file);
end
%=============================================================================
% Append a #include "name/module.iss" line after the last existing #include.
function ngen_wire_modules_iss(file, name)
  lines = ngen_file_to_lines(file);
  newInclude = ['#include "', name, '/module.iss"'];
  lastInclude = 0;
  for k = 1:numel(lines)
    if strcmp(strtrim(lines{k}), newInclude)
      return; % already present
    end
    if ~isempty(regexp(lines{k}, '^\s*#include\s+"', 'once'))
      lastInclude = k;
    end
  end
  if lastInclude == 0
    ngen_anchor_error(file);
  end
  lines = [lines(1:lastInclude), {newInclude}, lines(lastInclude + 1:end)];
  ngen_lines_to_file(lines, file);
end
%=============================================================================
function [lines, idx] = ngen_find_anchor(file, anchor)
  if ~isfile(file)
    ngen_anchor_error(file);
  end
  lines = ngen_file_to_lines(file);
  idx = 0;
  for k = 1:numel(lines)
    if ~isempty(strfind(lines{k}, anchor))
      idx = k;
      break;
    end
  end
  if idx == 0
    ngen_anchor_error(file);
  end
end
%=============================================================================
function indent = ngen_indent_of(lines, anchorIdx)
  indent = '    ';
  if anchorIdx + 1 <= numel(lines)
    tok = regexp(lines{anchorIdx + 1}, '^(\s*)\S', 'tokens', 'once');
    if ~isempty(tok)
      indent = tok{1};
    end
  end
end
%=============================================================================
function lines = ngen_file_to_lines(file)
  content = fileread(file);
  content = strrep(content, [char(13), char(10)], char(10));
  lines = regexp(content, char(10), 'split');
end
%=============================================================================
function ngen_lines_to_file(lines, file)
  filewrite(file, lines, 'unix');
end
%=============================================================================
function ngen_anchor_error(file)
  error('ngen:wiringAnchorNotFound', 'Wiring anchor not found in file: %s', file);
end
%=============================================================================
