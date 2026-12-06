%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen.publish: the generate -> build -> publish tail for a MACRO module.
%   A macro module has no native code, so the whole flow is TOOLCHAIN-FREE: it is
%   scaffolded, packaged into a '.nmz' and published into a LOCAL registry.json
%   redirected through NELSON_NMM_REGISTRY (the user's own registry is never
%   touched). DryRun writes nothing to the registry.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
oldRegistry = getenv('NELSON_NMM_REGISTRY');
parent = strrep([tempdir(), 'ngen_pub_', createGUID()], '\', '/');
NAME = 'pubmacro';
try
  mkdir(parent);

  % Scaffold a macro module (nmm-ready out of the box: module.json + builder.m).
  moduleDir = strrep(ngen.module(NAME, parent), '\', '/');
  assert_istrue(isfile([moduleDir, '/module.json']));
  assert_istrue(isfile([moduleDir, '/builder.m']));

  registryFile = [parent, '/registry.json'];
  dest = [parent, '/dest'];
  mkdir(dest);

  % (1) DryRun: report what would be published, write NOTHING to the registry.
  setenv('NELSON_NMM_REGISTRY', registryFile);
  rdry = ngen.publish(moduleDir, 'DryRun', true);
  assert_istrue(rdry.dry_run);
  assert_isequal(rdry.module, NAME);
  assert_istrue(isempty(rdry.package));
  % The registry file was NOT created by a dry run.
  assert_isfalse(isfile(registryFile));
  % The dry-run report knows the module name and that it is a dry run.
  assert_istrue(isstruct(rdry.publish));
  assert_istrue(rdry.publish.dry_run);
  assert_isequal(rdry.publish.package, NAME);

  % (2) Real publish into the temporary local registry.
  r = ngen.publish(moduleDir, 'Registry', registryFile, 'Dest', dest);
  assert_isfalse(r.dry_run);
  assert_isequal(r.module, NAME);
  % A '.nmz' was produced on disk.
  assert_istrue(~isempty(r.package));
  assert_istrue(isfile(r.package));
  assert_istrue(endsWith(r.package, '.nmz'));
  % The publish landed in the registry.
  assert_istrue(isstruct(r.publish));
  assert_istrue(r.publish.published);
  assert_isequal(r.publish.package, NAME);
  assert_istrue(isfile(registryFile));

  % The registry actually lists the published package.
  registry = jsondecode(fileread(registryFile));
  names = {};
  for k = 1:numel(registry.packages)
    names{end + 1} = registry.packages(k).name;
  end
  assert_istrue(any(strcmp(names, NAME)));

  % (3) A registry-less real publish is rejected with a clean error.
  setenv('NELSON_NMM_REGISTRY', '');
  failed = false;
  try
    ngen.publish(moduleDir, 'Dest', dest);
  catch ex
    failed = true;
    assert_istrue(startsWith(ex.identifier, 'ngen:registryRequired'));
  end
  assert_istrue(failed);

  % (4) A non-module directory is rejected with ngen:moduleRequired.
  notModule = [parent, '/notamodule'];
  mkdir(notModule);
  failed = false;
  try
    ngen.publish(notModule, 'Registry', registryFile);
  catch ex
    failed = true;
    assert_istrue(startsWith(ex.identifier, 'ngen:moduleRequired'));
  end
  assert_istrue(failed);

  setenv('NELSON_NMM_REGISTRY', oldRegistry);
  rmdir(parent, 's');
catch ex
  setenv('NELSON_NMM_REGISTRY', oldRegistry);
  if isdir(parent)
    try
      rmdir(parent, 's');
    catch
    end
  end
  rethrow(ex);
end
%=============================================================================
