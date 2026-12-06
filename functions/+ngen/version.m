%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% v = ngen.version()
%   Return the ngen version string.
%
% v = ngen.version(MODULEDIR)
%   Return the "version" of the module rooted at MODULEDIR (read-only).
%
% v = ngen.version(MODULEDIR, 'bump', 'major' | 'minor' | 'patch')
%   Bump the semantic version of the module rooted at MODULEDIR: read its
%   module.json "version" (which must be semver MAJOR.MINOR.PATCH), increment the
%   requested component (a 'major'/'minor' bump zeroes the lower components),
%   write the new value back into module.json (preserving the file formatting),
%   and prepend a dated entry to the module CHANGELOG.md (created if missing).
%   Returns the new version string. Raises ngen:invalidVersion when the
%   existing version is not semver, and ngen:existingFileExpected when
%   module.json is missing.
function v = version(NGEN_MODULEDIR, opts)
  arguments
    NGEN_MODULEDIR {ngen_mustBeOptionalExistingDirectory} = ''
    opts.bump {ngen_mustBeOptionalBumpComponent} = ''
  end
  if isempty(char(NGEN_MODULEDIR))
    v = ngen_version();
    return
  end
  moduleDir = ngen_fwd_slash(char(NGEN_MODULEDIR));
  jsonPath = [moduleDir, '/module.json'];
  [manifest, ok, err] = ngen_read_manifest(moduleDir);
  if ~ok
    error('ngen:existingFileExpectedSModuleJsonS', '%s/module.json: %s', moduleDir, err);
  end
  if ~isfield(manifest, 'version') || isempty(manifest.version)
    error('ngen:invalidVersionModuleJsonHasNo', 'module.json has no "version" field.');
  end
  current = char(manifest.version);
  bump = char(opts.bump);
  if isempty(bump)
    % No bump requested: just report the module current version.
    v = current;
    return
  end
  [major, minor, patch] = ngen_parse_semver(current);
  switch lower(bump)
    case 'major'
      major = major + 1; minor = 0; patch = 0;
    case 'minor'
      minor = minor + 1; patch = 0;
    case 'patch'
      patch = patch + 1;
  end
  newVersion = sprintf('%d.%d.%d', major, minor, patch);
  % Write module.json back, preserving its formatting (targeted field replace).
  raw = fileread(jsonPath);
  q = char(34);
  newField = [q, 'version', q, ': ', q, newVersion, q];
  oldField = [q, 'version', q, ': ', q, current, q];
  if ~isempty(strfind(raw, oldField))
    % Fast path: the exact field text (the shape the manifest is generated in).
    updated = strrep(raw, oldField, newField);
  else
    % Fallback: tolerate arbitrary whitespace; no backreferences (Nelson parses
    % a "$1" adjacent to a digit as group $1x), just rewrite the whole field.
    pattern = [q, 'version', q, '\s*:\s*', q, '[^', q, ']*', q];
    updated = regexprep(raw, pattern, newField, 'once');
  end
  ngen_txt_to_file(updated, jsonPath);
  % Prepend a dated entry to CHANGELOG.md (create it if absent).
  moduleName = ngen_module_name_of(moduleDir);
  if isfield(manifest, 'module') && ~isempty(manifest.module)
    moduleName = char(manifest.module);
  end
  ngen_version_update_changelog([moduleDir, '/CHANGELOG.md'], moduleName, newVersion);
  v = newVersion;
end
%=============================================================================
function [major, minor, patch] = ngen_parse_semver(value)
  tok = regexp(char(value), '^(\d+)\.(\d+)\.(\d+)([-+].*)?$', 'tokens', 'once');
  if isempty(tok)
    error('ngen:invalidVersionExistingVersionSNot', 'the existing version "%s" is not semver (MAJOR.MINOR.PATCH); cannot bump it.', char(value));
  end
  major = str2double(tok{1});
  minor = str2double(tok{2});
  patch = str2double(tok{3});
end
%=============================================================================
function ngen_version_update_changelog(changelogPath, moduleName, newVersion)
  c = clock();
  dateStr = sprintf('%04d-%02d-%02d', floor(c(1)), floor(c(2)), floor(c(3)));
  entry = ['## [', newVersion, '] - ', dateStr, char(10), char(10), ...
    '### Changed', char(10), char(10), ...
    '- Version bumped to ', newVersion, '.', char(10)];
  if ~isfile(changelogPath)
    header = ['# Changelog', char(10), char(10), ...
      'All notable changes to the `', moduleName, '` module are documented in this file.', char(10), char(10), ...
      'The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),', char(10), ...
      'and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).', char(10), char(10)];
    ngen_txt_to_file([header, entry], changelogPath);
    return
  end
  content = fileread(changelogPath);
  lines = strsplit(content, char(10), 'CollapseDelimiters', false);
  insertAt = 0;
  % Prefer inserting before the first versioned heading (## [x.y.z ...]).
  for k = 1:numel(lines)
    if ~isempty(regexp(lines{k}, '^##\s*\[[0-9]', 'once'))
      insertAt = k;
      break
    end
  end
  if insertAt == 0
    % No versioned heading yet: insert right after an [Unreleased] heading.
    for k = 1:numel(lines)
      if ~isempty(regexp(lines{k}, '^##\s*\[[Uu]nreleased\]', 'once'))
        insertAt = k + 1;
        while insertAt <= numel(lines) && isempty(strtrim(lines{insertAt}))
          insertAt = insertAt + 1;
        end
        break
      end
    end
  end
  entryLines = strsplit([entry, char(10)], char(10), 'CollapseDelimiters', false);
  if insertAt == 0
    % Append at the end.
    out = [lines, {''}, entryLines];
  else
    out = [lines(1:insertAt - 1), entryLines, lines(insertAt:end)];
  end
  ngen_txt_to_file(strjoin(out, char(10)), changelogPath);
end
%=============================================================================
