%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Headless core of ngen.newmodule: given a complete option set, scaffold the
% full module tree and write an nmm-complete module.json. No ui* calls, so it
% is testable without a display. Returns a report struct.
function result = ngen_scaffold_from_options(opts)
  arguments
    opts struct
  end
  o = ngen_newmodule_normalize(opts);
  moduleDir = [o.destination, '/', o.name];
  isBuiltin = double(strcmp(o.kind, 'builtin'));
  % 1) scaffold the complete tree (functions, loader, etc, help, tests, and
  % for a builtin the builtin sources and CMakeLists).
  ngen.module(o.name, o.destination, 'Kind', o.kind, 'Force', o.force, ...
    'Author', o.author, 'License', o.license, 'Version', o.version, ...
    'Description', o.summary, 'I18n', o.i18n);
  authorArgs = {};
  if ~isempty(o.author)
    authorArgs = {'authors', {o.author}};
  end
  % 2) overwrite the scaffolded manifest with the richer nmm manifest.
  nmm('init', moduleDir, 'module', o.name, 'title', o.title, ...
    'summary', o.summary, 'version', o.version, 'license', o.license, ...
    'nelson', o.nelson, 'platforms', o.platforms, 'keywords', o.keywords, ...
    'dependencies', o.dependencies, 'builtin', isBuiltin, authorArgs{:}, 'force', true);
  result = struct();
  result.created = true;
  result.path = moduleDir;
  result.manifest = jsondecode(fileread([moduleDir, '/module.json']));
  preview = nmm('init', moduleDir, 'module', o.name, 'title', o.title, ...
    'summary', o.summary, 'version', o.version, 'license', o.license, ...
    'nelson', o.nelson, 'platforms', o.platforms, 'keywords', o.keywords, ...
    'dependencies', o.dependencies, 'builtin', isBuiltin, authorArgs{:}, 'dryrun', true);
  if isstruct(preview) && isfield(preview, 'warnings')
    result.warnings = preview.warnings;
  else
    result.warnings = {};
  end
end
%=============================================================================
