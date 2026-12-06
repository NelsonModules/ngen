%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% report = ngen.publish(MODULEDIR)
% report = ngen.publish(MODULEDIR, 'Registry', PATH, 'Build', true, 'DryRun', false)
%   The generate -> build -> publish tail: validate a generated module rooted at
%   MODULEDIR, then package it into a '.nmz' and publish it into a LOCAL nmm
%   registry, all in one call.
%
%   The flow is:
%     1. MODULEDIR must be a MODULE directory (a module.json is required; a block
%        library is not publishable) - else ngen:moduleRequired.
%     2. The module is validated with ngen.doctor; any doctor error aborts the
%        publish with ngen:doctorErrors (fix the module first).
%     3. For a "builtin": true module, ngen.build is run first (unless
%        'Build' is false) so the native gateway is compiled before packaging.
%     4. The module is packaged with nmm('pack', ...) into a '.nmz' and published
%        into the local registry with nmm('publish', ...).
%
%   Options (name-value):
%     'Registry' (char, default '') a LOCAL registry path (registry.json). When
%                given it is exported as NELSON_NMM_REGISTRY for the nmm publish
%                call (and restored afterwards); when empty the existing
%                NELSON_NMM_REGISTRY is used. A real publish requires one, so an
%                unset registry raises ngen:registryRequired.
%     'Build'    (logical, default true) run ngen.build first for a builtin module
%                so its native gateway is compiled. A macro module has nothing to
%                compile and this is a no-op.
%     'DryRun'   (logical, default false) validate and report what WOULD be
%                published (module name and version) via nmm('pack', ..., '-dry-run')
%                WITHOUT writing a '.nmz' or touching the registry.
%     'Dest'     (char, default the parent of MODULEDIR) the directory the '.nmz'
%                is written into.
%
%   Returns a struct REPORT with fields:
%     .module    the module short name.
%     .dir       the module directory (forward-slashed).
%     .dry_run   logical, true for a dry run.
%     .built     logical, true when ngen.build was run.
%     .registry  the resolved registry path ('' for a dry run without one).
%     .package   the produced '.nmz' path ('' for a dry run).
%     .publish   the nmm publish result (real) or the nmm pack dry-run report.
%
%   nmm can only package a module that has a builder.m (every ngen-scaffolded
%   module ships one); packaging skips the module's own tests ('-no-tests') since
%   ngen.doctor already validated the tree.
function varargout = publish(NGEN_MODULEDIR, opts)
  arguments
    NGEN_MODULEDIR {ngen_mustBeExistingDirectory}
    opts.Registry {ngen_mustBeTextScalar} = ''
    opts.Build (1,1) {mustBeNumericOrLogical} = true
    opts.DryRun (1,1) {mustBeNumericOrLogical} = false
    opts.Dest {ngen_mustBeTextScalar} = ''
  end
  moduleDir = ngen_fwd_slash(char(NGEN_MODULEDIR));
  dryRun = logical(opts.DryRun);
  % --- (1) A module.json is required (a block library is not publishable). -----
  if ~isfile([moduleDir, '/module.json'])
    error('ngen:moduleRequiredNgenPublishModuledirModule', 'ngen.publish: MODULEDIR must be a module directory (a module.json is required); a block library is not publishable.');
  end
  [manifest, ok, ~] = ngen_read_manifest(moduleDir);
  if ~ok || ~isstruct(manifest)
    manifest = struct();
  end
  moduleName = ngen_publish_module_name(moduleDir, manifest);
  isBuiltin = isfield(manifest, 'builtin') && ~isempty(manifest.builtin) && logical(manifest.builtin);
  % --- (2) Validate: a doctor error aborts the publish. -----------------------
  health = ngen.doctor(moduleDir);
  if ~health.ok
    error('ngen:doctorErrors', 'ngen.publish: the module has %s ngen.doctor error(s) and cannot be published: %s', int2str(numel(health.errors)), strjoin(health.errors, ' '));
  end
  % --- Resolve the registry (a real publish requires a local one). ------------
  registry = char(opts.Registry);
  if isempty(registry)
    registry = getenv('NELSON_NMM_REGISTRY');
  end
  if ~dryRun && isempty(registry)
    error('ngen:registryRequired', 'ngen.publish: a writable local registry is required to publish; pass ''Registry'', ''<path-to-registry.json>'' or set the NELSON_NMM_REGISTRY environment variable.');
  end
  % --- Resolve the '.nmz' destination (default: the module's parent). ---------
  dest = char(opts.Dest);
  if isempty(dest)
    dest = ngen_fwd_slash(fileparts(moduleDir));
  else
    dest = ngen_fwd_slash(dest);
  end
  % --- (3) Build a builtin first so its native gateway is compiled. ------------
  built = false;
  if isBuiltin && logical(opts.Build) && ~dryRun
    ngen.build(moduleDir);
    built = true;
  end
  % --- Assemble the report. ---------------------------------------------------
  report = struct();
  report.module = moduleName;
  report.dir = moduleDir;
  report.dry_run = dryRun;
  report.built = built;
  report.registry = registry;
  report.package = '';
  report.publish = [];
  % --- (4) Package and publish (nmm reads NELSON_NMM_REGISTRY at call time). ---
  oldRegistry = getenv('NELSON_NMM_REGISTRY');
  if ~isempty(registry)
    setenv('NELSON_NMM_REGISTRY', registry);
  end
  try
    if dryRun
      % Pack into a throwaway directory and report what WOULD be published with
      % nmm('publish', ..., '-dry-run') (which never writes the registry), then
      % remove the temporary '.nmz' so a dry run leaves nothing behind.
      tmpDest = ngen_fwd_slash([tempdir(), 'ngen_pub_dry_', createGUID()]);
      mkdir(tmpDest);
      try
        pkg = nmm('pack', moduleDir, tmpDest, '-no-tests');
        report.publish = nmm('publish', pkg, '-dry-run');
      catch ex
        ngen_publish_rmdir(tmpDest);
        rethrow(ex);
      end
      ngen_publish_rmdir(tmpDest);
    else
      report.package = nmm('pack', moduleDir, dest, '-no-tests');
      report.publish = nmm('publish', report.package);
    end
    setenv('NELSON_NMM_REGISTRY', oldRegistry);
  catch ex
    setenv('NELSON_NMM_REGISTRY', oldRegistry);
    rethrow(ex);
  end
  if nargout > 0
    varargout{1} = report;
    return
  end
  ngen_publish_print(report);
end
%=============================================================================
% Resolve the module short name: the manifest "module" field, else "title", else
% the directory name.
function name = ngen_publish_module_name(moduleDir, manifest)
  if isfield(manifest, 'module') && ~isempty(manifest.module)
    name = char(manifest.module);
  elseif isfield(manifest, 'title') && ~isempty(manifest.title)
    name = char(manifest.title);
  else
    name = ngen_module_name_of(moduleDir);
  end
end
%=============================================================================
function ngen_publish_rmdir(p)
  if isdir(p)
    try
      rmdir(p, 's');
    catch
    end
  end
end
%=============================================================================
function ngen_publish_print(report)
  if report.dry_run
    fprintf('ngen.publish: DRY RUN for "%s" (nothing written).\n', report.module);
    return
  end
  fprintf('ngen.publish: published "%s".\n', report.module);
  fprintf('  package:  %s\n', report.package);
  fprintf('  registry: %s\n', report.registry);
end
%=============================================================================
