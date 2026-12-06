%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% report = ngen.lint(MODULEDIR)
%   Run convention checks over the source files of a generated module rooted at
%   MODULEDIR and return a report struct with fields:
%     .ok       logical, true when there are no errors;
%     .errors   cellstr of convention violations;
%     .warnings cellstr of non-fatal advisories.
%
%   The .m / C / C++ sources under MODULEDIR are scanned for: non-ASCII bytes
%   (error), an unsubstituted template token @NGEN_*@ (error), a reference to a
%   proprietary tool name (error), and, for a .m file that defines a primary
%   function, a function name that does not match the file name (error). A source
%   file with no SPDX license header is reported as a warning.
function varargout = lint(NGEN_MODULEDIR)
  arguments
    NGEN_MODULEDIR {ngen_mustBeExistingDirectory}
  end
  moduleDir = ngen_fwd_slash(char(NGEN_MODULEDIR));
  errors = {};
  warnings = {};
  files = ngen_collect_files(moduleDir, {'.m', '.c', '.cc', '.cxx', '.cpp', '.h', '.hpp'});
  for k = 1:numel(files)
    path = files{k};
    rel = ngen_relpath(moduleDir, path);
    content = fileread(path);
    if any(double(content) > 127)
      errors{end + 1} = [rel, ': non-ASCII characters found.'];
    end
    if ~isempty(regexp(content, '@NGEN_[A-Za-z0-9_]*@', 'once'))
      errors{end + 1} = [rel, ': unsubstituted template token @NGEN_*@ found.'];
    end
    if ~isempty(regexpi(content, ngen_proprietary_names_pattern(), 'once'))
      errors{end + 1} = [rel, ': reference to a proprietary tool name found.'];
    end
    if ~contains(content, 'SPDX-License-Identifier')
      warnings{end + 1} = [rel, ': no SPDX license header found.'];
    end
    if length(rel) >= 2 && strcmp(lower(path(end-1:end)), '.m')
      declared = ngen_primary_function_name(content);
      if ~isempty(declared)
        [~, base] = fileparts(path);
        if ~strcmp(declared, base)
          errors{end + 1} = [rel, ': primary function "', declared, '" does not match the file name "', base, '".'];
        end
      end
    end
  end
  report = struct();
  report.ok = isempty(errors);
  report.errors = errors;
  report.warnings = warnings;
  if nargout > 0
    varargout{1} = report;
    return
  end
  % No output requested: print a compact pass/fail summary instead of dumping
  % the raw struct.
  ngen_lint_print(report);
end
%=============================================================================
function ngen_lint_print(report)
  if report.ok
    status = 'OK';
  else
    status = 'FAILED';
  end
  fprintf('ngen.lint: %s - %d error(s), %d warning(s)\n', ...
    status, numel(report.errors), numel(report.warnings));
  for k = 1:numel(report.errors)
    fprintf('  [error]   %s\n', report.errors{k});
  end
  for k = 1:numel(report.warnings)
    fprintf('  [warning] %s\n', report.warnings{k});
  end
end
%=============================================================================
function name = ngen_primary_function_name(content)
  name = '';
  lines = strsplit(content, char(10));
  for k = 1:numel(lines)
    line = lines{k};
    if isempty(regexp(line, '^\s*function\b', 'once'))
      continue
    end
    % Primary function name: the identifier after '=' when there are outputs,
    % else the identifier right after 'function', with or without a '(' list.
    patterns = {'=\s*([A-Za-z_][A-Za-z0-9_]*)\s*\(', ...
      'function\s+([A-Za-z_][A-Za-z0-9_]*)\s*\(', ...
      'function\s+([A-Za-z_][A-Za-z0-9_]*)\s*$'};
    for p = 1:numel(patterns)
      tok = regexp(line, patterns{p}, 'tokens');
      if ~isempty(tok)
        name = tok{1}{1};
        return
      end
    end
    return
  end
end
%=============================================================================
function pattern = ngen_proprietary_names_pattern()
  % The proprietary tool names lint flags, assembled from character codes so the
  % literal names never appear in ngen's own sources (which lint would then
  % flag, and which the repository's no-proprietary-name policy forbids).
  names = {char([109 97 116 108 97 98]), ...
    char([115 105 109 117 108 105 110 107]), ...
    char([109 97 116 104 119 111 114 107 115])};
  pattern = strjoin(names, '|');
end
%=============================================================================
function rel = ngen_relpath(root, path)
  rel = path;
  root = ngen_fwd_slash(root);
  path = ngen_fwd_slash(path);
  if length(path) > length(root) && strcmp(path(1:length(root)), root)
    rel = path(length(root) + 1:end);
    while ~isempty(rel) && strcmp(rel(1), '/')
      rel = rel(2:end);
    end
  end
end
%=============================================================================
