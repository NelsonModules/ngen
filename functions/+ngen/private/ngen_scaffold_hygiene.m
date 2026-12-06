%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% created = ngen_scaffold_hygiene(TARGET, META, TEMPLATE)
% created = ngen_scaffold_hygiene(TARGET, META, TEMPLATE, ONLYMISSING)
%   Emit the standard "hygiene" files into a freshly scaffolded module TARGET so
%   it is immediately publishable:
%     LICENSE                     the full license text for META.License, with
%                                 the year and author filled in for the
%                                 fill-in licenses (MIT / BSD-3-Clause /
%                                 Apache-2.0); a NOTICE is added for Apache-2.0.
%     CHANGELOG.md                Keep a Changelog file with an initial entry.
%     .gitignore                  ignore rules for a Nelson module build tree.
%     .editorconfig               utf-8 / lf / trim / final-newline conventions.
%     nelson-format.json          default nelson-format config (indent 2, recurse
%                                 into subfolders) so `nelson-format .` reformats
%                                 the module tree consistently.
%     .github/workflows/tests.yml a minimal GitHub Actions test workflow.
%   The assets live under templates/licenses and templates/common; the right
%   license file is selected by its SPDX id. TARGET is the created module
%   directory; META is the metadata struct (see ngen_meta_from_opts); TEMPLATE
%   is the scaffolding template id (unused today, kept for symmetry).
%
%   ONLYMISSING (logical, default false): when true, only files that do NOT
%   already exist are written (used by ngen.doctor 'Fix' to BACKFILL the hygiene
%   files of an older module without clobbering any the maintainer edited); when
%   false every file is written (the scaffolding behavior, unchanged).
%   Returns CREATED, a cellstr of the paths actually written.
function created = ngen_scaffold_hygiene(target, meta, template, onlyMissing)
  if nargin < 4 || isempty(onlyMissing)
    onlyMissing = false;
  end
  onlyMissing = logical(onlyMissing);
  target = ngen_fwd_slash(char(target));
  [licenseId, author, yearStr, dateStr, moduleName, version] = ngen_hygiene_values(target, meta);
  root = ngen_module_root();
  tokenNames = {'@NGEN_YEAR@', '@NGEN_AUTHOR@', '@NGEN_NAME@', '@NGEN_VERSION@', '@NGEN_DATE@'};
  tokenValues = {yearStr, author, moduleName, version, dateStr};
  created = {};
  % --- LICENSE (selected by SPDX id; a NOTICE for Apache-2.0). ---------------
  licensePath = [target, '/LICENSE'];
  if ~(onlyMissing && isfile(licensePath))
    licenseAsset = [root, '/templates/licenses/', licenseId, '.txt'];
    if isfile(licenseAsset)
      ngen_hygiene_render(licenseAsset, licensePath, tokenNames, tokenValues);
    else
      % Unknown SPDX id: still emit a LICENSE that names it and points at the
      % canonical text, so the module is not left without one.
      fallback = ['SPDX-License-Identifier: ', licenseId, char(10), char(10), ...
        'This module is licensed under ', licenseId, '.', char(10), ...
        'See https://spdx.org/licenses/', licenseId, '.html for the full text.', char(10)];
      ngen_txt_to_file(fallback, licensePath);
    end
    created{end + 1} = licensePath;
  end
  noticeAsset = [root, '/templates/licenses/', licenseId, '.NOTICE.txt'];
  noticePath = [target, '/NOTICE'];
  if isfile(noticeAsset) && ~(onlyMissing && isfile(noticePath))
    ngen_hygiene_render(noticeAsset, noticePath, tokenNames, tokenValues);
    created{end + 1} = noticePath;
  end
  % --- CHANGELOG.md / .gitignore / .editorconfig / .nmignore ----------------
  created = ngen_hygiene_maybe(created, [root, '/templates/common/CHANGELOG.md.in'], ...
    [target, '/CHANGELOG.md'], tokenNames, tokenValues, onlyMissing);
  created = ngen_hygiene_maybe(created, [root, '/templates/common/gitignore.in'], ...
    [target, '/.gitignore'], tokenNames, tokenValues, onlyMissing);
  created = ngen_hygiene_maybe(created, [root, '/templates/common/editorconfig.in'], ...
    [target, '/.editorconfig'], tokenNames, tokenValues, onlyMissing);
  created = ngen_hygiene_maybe(created, [root, '/templates/common/nmignore.in'], ...
    [target, '/.nmignore'], tokenNames, tokenValues, onlyMissing);
  created = ngen_hygiene_maybe(created, [root, '/templates/common/nelson-format.json.in'], ...
    [target, '/nelson-format.json'], tokenNames, tokenValues, onlyMissing);
  % --- .github/workflows/tests.yml ------------------------------------------
  workflowDir = [target, '/.github/workflows'];
  workflowPath = [workflowDir, '/tests.yml'];
  if ~(onlyMissing && isfile(workflowPath))
    if ~isdir(workflowDir)
      mkdir(workflowDir);
    end
    ngen_hygiene_render([root, '/templates/common/github-tests.yml.in'], ...
      workflowPath, tokenNames, tokenValues);
    created{end + 1} = workflowPath;
  end
end
%=============================================================================
% Render ASSETPATH to DESTPATH unless ONLYMISSING and DESTPATH already exists;
% append DESTPATH to CREATED when it was written.
function created = ngen_hygiene_maybe(created, assetPath, destPath, tokenNames, tokenValues, onlyMissing)
  if onlyMissing && isfile(destPath)
    return
  end
  ngen_hygiene_render(assetPath, destPath, tokenNames, tokenValues);
  created{end + 1} = destPath;
end
%=============================================================================
function [licenseId, author, yearStr, dateStr, moduleName, version] = ngen_hygiene_values(target, meta)
  d = ngen_metadata_defaults();
  licenseId = d.License;
  if isfield(meta, 'License') && ~isempty(meta.License)
    licenseId = char(meta.License);
  end
  version = d.Version;
  if isfield(meta, 'Version') && ~isempty(meta.Version)
    version = char(meta.Version);
  end
  [~, moduleName] = fileparts(target);
  moduleName = char(moduleName);
  author = '';
  if isfield(meta, 'Author') && ~isempty(meta.Author)
    author = char(meta.Author);
  end
  if isempty(author)
    author = ['The ', moduleName, ' authors'];
  end
  c = clock();
  yearStr = sprintf('%d', floor(c(1)));
  dateStr = sprintf('%04d-%02d-%02d', floor(c(1)), floor(c(2)), floor(c(3)));
end
%=============================================================================
function ngen_hygiene_render(assetPath, destPath, tokenNames, tokenValues)
  content = fileread(assetPath);
  for k = 1:numel(tokenNames)
    content = strrep(content, tokenNames{k}, tokenValues{k});
  end
  ngen_txt_to_file(content, destPath);
end
%=============================================================================
