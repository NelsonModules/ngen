%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% report = ngen.diff(MODULEDIR)
%          ngen.diff(MODULEDIR)
%   Regeneration PREVIEW: re-derive the module's generated gateway artifacts
%   (Gateway.cpp and the per-builtin <name>Builtin.hpp declaration headers) from
%   the builtins currently present on disk, and diff them against the on-disk
%   files WITHOUT writing anything. This is the read-only complement of the
%   DryRun / Force options: it shows exactly what a regeneration WOULD change.
%
%   Only the artifacts ngen can re-derive losslessly from the module's own state
%   are compared: Gateway.cpp (the builtin table) and each <name>Builtin.hpp
%   (recovered from the discovered builtin set). The per-builtin <name>Builtin.cpp
%   bodies are NOT previewed, because their original type information is not
%   recoverable from the generated sources alone. A macro module (no builtins)
%   has nothing to regenerate and yields an empty diff.
%
%   Returns a struct REPORT with the fields:
%     .path      the module path.
%     .clean     true when nothing would change (an empty diff).
%     .changed   a cellstr of the changed artifact paths (relative to MODULEDIR).
%     .files     a struct array, one entry per changed artifact, with the fields
%                .name (path relative to MODULEDIR), .status ('modified' | 'added'
%                | 'removed') and .diff (a unified-style text diff).
%
%   With no output requested, a readable summary is printed instead.
function varargout = diff(NGEN_MODULEDIR)
  arguments
    NGEN_MODULEDIR {ngen_mustBeExistingDirectory}
  end
  moduleDir = ngen_fwd_slash(char(NGEN_MODULEDIR));

  report = struct();
  report.path = moduleDir;
  report.clean = true;
  report.changed = {};
  report.files = struct('name', {}, 'status', {}, 'diff', {});

  art = ngen_builtin_artifacts(moduleDir);
  if art.isBuiltin && ~isempty(art.descriptors)
    % (1) Gateway.cpp: regenerate the table from the discovered builtin set.
    gatewayNew = strjoin(ngen_generate_gateway_cpp(art.descriptors), char(10));
    report = local_compare(report, moduleDir, art.gatewayCpp, gatewayNew);

    % (2) Each <name>Builtin.hpp declaration header.
    for k = 1:numel(art.descriptors)
      d = art.descriptors(k);
      hppPath = [art.incDir, '/', d.NELSON_NAME, 'Builtin.hpp'];
      hppNew = strjoin(ngen_generate_builtin_hpp(d), char(10));
      report = local_compare(report, moduleDir, hppPath, hppNew);
    end
  end

  report.clean = isempty(report.changed);

  if nargout > 0
    varargout{1} = report;
    return
  end
  local_print(report);
end
%=============================================================================
% Compare a single artifact's regenerated CONTENT against its on-disk file and,
% when they differ, append an entry to the report.
function report = local_compare(report, moduleDir, absPath, newContent)
  rel = local_relpath(moduleDir, absPath);
  if isfile(absPath)
    oldContent = fileread(absPath);
    d = ngen_text_diff(oldContent, newContent, rel);
    if isempty(d)
      return
    end
    status = 'modified';
  else
    d = ngen_text_diff('', newContent, rel);
    status = 'added';
  end
  report.changed{end + 1} = rel;
  entry = struct('name', rel, 'status', status, 'diff', d);
  report.files(end + 1) = entry;
end
%=============================================================================
function rel = local_relpath(moduleDir, absPath)
  absPath = ngen_fwd_slash(char(absPath));
  prefix = [moduleDir, '/'];
  if strncmp(absPath, prefix, length(prefix))
    rel = absPath(length(prefix) + 1:end);
  else
    rel = absPath;
  end
end
%=============================================================================
function local_print(report)
  fprintf('%s\n', ['ngen.diff: ', report.path]);
  if report.clean
    fprintf('  %s\n', _('no changes: the generated artifacts are up to date.'));
    return
  end
  fprintf('  %s\n', sprintf(_('%d artifact(s) would change:'), numel(report.files)));
  for k = 1:numel(report.files)
    f = report.files(k);
    fprintf('  [%s] %s\n', f.status, f.name);
  end
  fprintf('\n');
  for k = 1:numel(report.files)
    fprintf('%s\n', report.files(k).diff);
    fprintf('\n');
  end
end
%=============================================================================
