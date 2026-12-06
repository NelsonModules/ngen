%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% A module scaffolded by ngen.module is nmm-ready OUT OF THE BOX: the generated
% module.json carries the exact schema nmm_validate requires (a top-level
% "module" short name, "platforms", a top-level "nelson" range and a plain
% name -> constraint "dependencies" struct) and the generated builder.m makes the
% directory a first-class nmm local module. No ngen.wrap compensation is applied
% here: nmm is driven directly on the freshly generated tree.
%
%   - A MACRO module (no native code) validates, installs, packages and publishes
%     (dry-run) TOOLCHAIN-FREE.
%   - A BUILTIN module validates toolchain-free (schema check); its full
%     build + install + package + publish pipeline is GATED on a C/C++ toolchain
%     (a builtin needs its native gateway compiled first).
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
oldRegistry = getenv('NELSON_NMM_REGISTRY');
parent = ngen_mjn_fwd([tempdir(), 'ngen_mjn_', createGUID()]);
MACRO = 'mjnmacro';
BUILTIN = 'mjnbuiltin';

% Clear any leftover install from an interrupted run.
ngen_mjn_reset(MACRO);
ngen_mjn_reset(BUILTIN);

try
  mkdir(parent);
  dest = [parent, '/dest'];
  mkdir(dest);
  % Publish to a throwaway registry so the user's own registry is never touched.
  registryFile = [parent, '/registry.json'];
  setenv('NELSON_NMM_REGISTRY', registryFile);

  % ---------------------------------------------------------------- MACRO ----
  macroDir = ngen_mjn_fwd(ngen.module(MACRO, parent));

  % The template shipped the nmm-required artifacts, unchanged.
  assert_istrue(isfile([macroDir, '/builder.m']));
  manifest = jsondecode(fileread([macroDir, '/module.json']));
  assert_isequal(manifest.module, MACRO);
  assert_isequal(manifest.nelson, '>=2.0.0');
  assert_isequal(manifest.builtin, false);
  assert_istrue(iscellstr(manifest.platforms) && any(strcmp(manifest.platforms, 'all')));
  assert_istrue(isstruct(manifest.dependencies));
  assert_istrue(isempty(fieldnames(manifest.dependencies)));

  % nmm accepts the generated tree with NO reshaping.
  assert_istrue(nmm('validate', macroDir));
  nmm('install', macroDir, '-no-tests');
  assert_istrue(ngen_mjn_installed(MACRO));
  macroPkg = nmm('package', MACRO, dest);
  assert_istrue(isfile(macroPkg));
  assert_istrue(endsWith(macroPkg, '.nmz'));
  macroPub = nmm('publish', macroPkg, '-dry-run');
  assert_istrue(isstruct(macroPub));
  assert_isequal(macroPub.package, MACRO);
  assert_istrue(macroPub.dry_run);
  ngen_mjn_reset(MACRO);

  % -------------------------------------------------------------- BUILTIN ----
  builtinDir = ngen_mjn_fwd(ngen.module(BUILTIN, parent, 'Kind', 'builtin'));
  assert_istrue(isfile([builtinDir, '/builder.m']));
  binfo = jsondecode(fileread([builtinDir, '/module.json']));
  assert_isequal(binfo.module, BUILTIN);
  assert_isequal(binfo.builtin, true);
  assert_isequal(binfo.nelson, '>=2.0.0');
  assert_istrue(isstruct(binfo.dependencies));
  % Schema validation is toolchain-free (no gateway compiled yet).
  assert_istrue(nmm('validate', builtinDir));

  % Full builtin pipeline is GATED: it needs the native gateway compiled first.
  if havecompiler()
    ngen_mjn_build_sample(builtinDir, BUILTIN);
    built = false;
    try
      ngen.build(builtinDir);
      built = true;
    catch ex
      if ~startsWith(ex.identifier, 'ngen:toolchainNotFound')
        rethrow(ex);
      end
    end
    if built
      nmm('install', builtinDir, '-no-tests');
      assert_istrue(ngen_mjn_installed(BUILTIN));
      builtinPkg = nmm('package', BUILTIN, dest);
      assert_istrue(isfile(builtinPkg));
      assert_istrue(endsWith(builtinPkg, '.nmz'));
      builtinPub = nmm('publish', builtinPkg, '-dry-run');
      assert_istrue(isstruct(builtinPub));
      assert_isequal(builtinPub.package, BUILTIN);
      ngen_mjn_reset(BUILTIN);
    end
  end

  setenv('NELSON_NMM_REGISTRY', oldRegistry);
  if isdir(parent)
    rmdir(parent, 's');
  end
catch ex
  ngen_mjn_reset(MACRO);
  ngen_mjn_reset(BUILTIN);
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
function p = ngen_mjn_fwd(p)
  p = strrep(p, '\', '/');
end
%=============================================================================
function tf = ngen_mjn_installed(name)
  tf = false;
  try
    lst = nmm('list');
    tf = isstruct(lst) && isfield(lst, name);
  catch
    tf = false;
  end
end
%=============================================================================
function ngen_mjn_reset(name)
  try
    if ismodule(name)
      removemodule(name);
    end
  catch
  end
  try
    nmm('uninstall', name);
  catch
  end
end
%=============================================================================
% Author a tiny native C symbol and generate the wrapper + gateway so the fresh
% builtin scaffold has real sources to compile.
function ngen_mjn_build_sample(moduleDir, name)
  filewrite([moduleDir, '/builtin/cpp/c_add.c'], { ...
    'int c_add(const int *A, const int *B, int *R)', ...
    '{', ...
    '    *R = *A + *B;', ...
    '    return 0;', ...
    '}' });
  F = struct();
  F.NELSON_NAME = [name, '_add'];
  F.NELSON_NAMESPACE = 'Mjn';
  F.MODULE_NAME = name;
  F.SYMBOL = 'c_add';
  F.LANGUAGE = 'c';
  F.VARIABLES = struct([]);
  F.VARIABLES(1).NAME = 'A'; F.VARIABLES(1).TYPE = 'integer'; F.VARIABLES(1).MODE = 'input';
  F.VARIABLES(2).NAME = 'B'; F.VARIABLES(2).TYPE = 'integer'; F.VARIABLES(2).MODE = 'input';
  F.VARIABLES(3).NAME = 'R'; F.VARIABLES(3).TYPE = 'integer'; F.VARIABLES(3).MODE = 'output';
  ngen.gateway(F, moduleDir);
end
%=============================================================================
