%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% report = ngen.status(MODULEDIR)
%          ngen.status(MODULEDIR)
%   Freshness view of a module's generated artifacts. Derived from ngen.info plus
%   file modification times: it lists the generated artifacts (Gateway.cpp, and
%   the builtin project / CMakeLists.txt when the module has one) and reports,
%   for each, whether it is up-to-date with respect to its sources, stale (a
%   source is newer than the artifact) or missing. Nothing is written or modified.
%
%   The sources compared against an artifact are the module manifest
%   (module.json), the <name>Builtin.hpp declaration headers and any .json
%   descriptor files: an artifact is 'stale' when the newest of its sources is
%   strictly newer than the artifact.
%
%   Returns a struct REPORT with the fields:
%     .path   the module path.
%     .kind   'macro' or 'builtin' (from ngen.info).
%     .ok     true when no tracked artifact is stale or missing.
%     .items  a struct array, one entry per tracked artifact, with the fields
%             .name (path relative to MODULEDIR), .state ('up-to-date' | 'stale'
%             | 'missing'), .artifact (the artifact mtime as a datenum, NaN when
%             missing) and .newestSource (the newest source mtime as a datenum,
%             NaN when there is no source).
%
%   With no output requested, a tidy aligned table is printed instead. A macro
%   module has no generated artifacts to track and reports .ok = true with an
%   empty .items.
function varargout = status(NGEN_MODULEDIR)
  arguments
    NGEN_MODULEDIR {ngen_mustBeExistingDirectory}
  end
  moduleDir = ngen_fwd_slash(char(NGEN_MODULEDIR));

  info = ngen.info(moduleDir);

  report = struct();
  report.path = moduleDir;
  report.kind = info.kind;
  report.ok = true;
  report.items = struct('name', {}, 'state', {}, 'artifact', {}, 'newestSource', {});

  art = ngen_builtin_artifacts(moduleDir);

  % The source set every generated artifact is measured against.
  sources = {};
  manifest = [moduleDir, '/module.json'];
  if isfile(manifest)
    sources{end + 1} = manifest;
  end
  sources = [sources, art.headers];
  jsons = ngen_status_json_descriptors(moduleDir);
  sources = [sources, jsons];
  newestSource = ngen_status_newest(sources);

  if strcmp(info.kind, 'builtin')
    % (1) The gateway table.
    if art.flat
      gatewayPath = [moduleDir, '/Gateway.cpp'];
    else
      gatewayPath = [moduleDir, '/builtin/cpp/Gateway.cpp'];
    end
    report = ngen_status_add(report, moduleDir, gatewayPath, newestSource);

    % (2) The hand-maintained build description(s), when present: the
    %     internal-builtin Visual Studio project(s) and a CMakeLists.txt. A
    %     builtin made by ngen.module has neither (builder.m writes the build
    %     files into build/ at build time), so nothing more is tracked then.
    vcxprojs = ngen_status_vcxprojs(moduleDir);
    for k = 1:numel(vcxprojs)
      report = ngen_status_add(report, moduleDir, vcxprojs{k}, newestSource);
    end
    cmake = [moduleDir, '/CMakeLists.txt'];
    if isfile(cmake)
      report = ngen_status_add(report, moduleDir, cmake, newestSource);
    end
  end

  for k = 1:numel(report.items)
    if ~strcmp(report.items(k).state, 'up-to-date')
      report.ok = false;
    end
  end

  if nargout > 0
    varargout{1} = report;
    return
  end
  ngen_status_print(report);
end
%=============================================================================
function report = ngen_status_add(report, moduleDir, artifactPath, newestSource)
  rel = ngen_status_relpath(moduleDir, artifactPath);
  artMtime = ngen_status_mtime(artifactPath);
  if isnan(artMtime)
    state = 'missing';
  elseif ~isnan(newestSource) && newestSource > artMtime
    state = 'stale';
  else
    state = 'up-to-date';
  end
  entry = struct('name', rel, 'state', state, 'artifact', artMtime, 'newestSource', newestSource);
  report.items(end + 1) = entry;
end
%=============================================================================
function m = ngen_status_mtime(path)
  m = NaN;
  if isfile(path)
    d = dir(path);
    if ~isempty(d)
      m = d(1).datenum;
    end
  end
end
%=============================================================================
function m = ngen_status_newest(paths)
  m = NaN;
  for k = 1:numel(paths)
    v = ngen_status_mtime(paths{k});
    if ~isnan(v) && (isnan(m) || v > m)
      m = v;
    end
  end
end
%=============================================================================
function list = ngen_status_json_descriptors(moduleDir)
  list = {};
  files = dir([moduleDir, '/*.json']);
  for k = 1:numel(files)
    if files(k).isdir
      continue
    end
    if strcmpi(files(k).name, 'module.json')
      continue
    end
    list{end + 1} = ngen_fwd_slash([moduleDir, '/', files(k).name]);
  end
end
%=============================================================================
function list = ngen_status_vcxprojs(moduleDir)
  list = {};
  candidates = {[moduleDir, '/builtin/c'], [moduleDir, '/builtin/cpp']};
  for c = 1:numel(candidates)
    d = candidates{c};
    if ~isdir(d)
      continue
    end
    files = dir([d, '/*.vcxproj']);
    for k = 1:numel(files)
      if ~files(k).isdir
        list{end + 1} = ngen_fwd_slash([d, '/', files(k).name]);
      end
    end
  end
end
%=============================================================================
function rel = ngen_status_relpath(moduleDir, absPath)
  absPath = ngen_fwd_slash(char(absPath));
  prefix = [moduleDir, '/'];
  if strncmp(absPath, prefix, length(prefix))
    rel = absPath(length(prefix) + 1:end);
  else
    rel = absPath;
  end
end
%=============================================================================
function ngen_status_print(report)
  fprintf('%s\n', ['ngen.status: ', report.path]);
  if isempty(report.items)
    fprintf('  %s\n', sprintf(_('no generated artifacts to track (kind: %s).'), report.kind));
    return
  end
  width = 0;
  for k = 1:numel(report.items)
    width = max(width, length(report.items(k).name));
  end
  for k = 1:numel(report.items)
    it = report.items(k);
    pad = repmat(' ', 1, width - length(it.name));
    fprintf('  %s%s : %s\n', it.name, pad, it.state);
  end
end
%=============================================================================
