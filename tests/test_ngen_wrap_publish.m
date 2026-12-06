%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Gated publish test for the flagship ngen.wrap verb: point it at a real C
% header + static library, build the module and, in the SAME command, PACKAGE it
% into a '.nmz' and PUBLISH it into a LOCAL registry.json.
%
%   ngen.wrap(header, ..., 'Build', true, 'Publish', true) runs the full C
%   pipeline, then registers the built module with nmm, packages it with
%   nmm('package', ...) and publishes it with nmm('publish', ...). The publish
%   registry is redirected to a temporary registry.json through the
%   NELSON_NMM_REGISTRY environment variable (read by nmm at call time), so the
%   user's own registry is never touched.
%
% Asserts a '.nmz' is produced and the publish result (with its registry entry)
% is returned. The temporary registry and the installed module are removed.
%
% Gated: skips cleanly when cmake, a compiler or the Nelson SDK is absent
% (packaging a builtin module needs them). SHORT tempdir() paths are used.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
NAME = 'wrappub';
parent = ngen_wrapp_fwd([tempdir(), 'ngwp_', createGUID()]);
loaded = false;
oldRegistry = getenv('NELSON_NMM_REGISTRY');

cmakeExe = ngen_wrapp_locate_cmake();
if isempty(cmakeExe) || ~havecompiler()
  return % no toolchain: skip cleanly (packaging a builtin needs a compiler)
end

% Clear any leftover install from an interrupted run.
try
  if ismodule(NAME), removemodule(NAME); end
catch
end
try
  nmm('uninstall', NAME);
catch
end

try
  mkdir(parent);

  % Author + compile the external static library.
  extDir = [parent, '/ext'];
  mkdir(extDir);
  filewrite([extDir, '/wrappub.h'], {'int wrappub_add(int a, int b);'});
  filewrite([extDir, '/wrappub.c'], { ...
    'int wrappub_add(int a, int b)', '{', '    return a + b;', '}' });
  filewrite([extDir, '/CMakeLists.txt'], { ...
    'cmake_minimum_required(VERSION 3.16)', ...
    'project(wrappub C)', ...
    'add_library(wrappub STATIC wrappub.c)' });

  extBuild = [extDir, '/build'];
  cfg = ['"', cmakeExe, '" -S "', extDir, '" -B "', extBuild, '"'];
  if ispc()
    cfg = [cfg, ' -A x64'];
  end
  [s1, ~] = system(cfg);
  if s1 ~= 0
    rmdir(parent, 's');
    return % cannot configure the fixture library: skip
  end
  [s2, ~] = system(['"', cmakeExe, '" --build "', extBuild, '" --config Release']);
  if s2 ~= 0
    rmdir(parent, 's');
    return % cannot build the fixture library: skip
  end
  staticLib = ngen_wrapp_find_static_lib(extBuild);
  if isempty(staticLib)
    rmdir(parent, 's');
    return % fixture static library not produced: skip
  end

  % Redirect the publish registry to a temporary file (nmm reads the env var at
  % call time, so it must be set BEFORE the wrap call).
  dest = [parent, '/dest'];
  mkdir(dest);
  registryFile = [parent, '/registry.json'];
  setenv('NELSON_NMM_REGISTRY', registryFile);

  % One command: detect -> generate -> build -> load -> package -> publish.
  try
    r = ngen.wrap([extDir, '/wrappub.h'], 'Name', NAME, 'Dest', dest, ...
      'Library', staticLib, 'IncludeDir', extDir, 'Build', true, 'Publish', true);
  catch ex
    if startsWith(ex.identifier, 'ngen:toolchainNotFound')
      cleanup_publish(NAME, parent, oldRegistry);
      return % Nelson SDK absent: skip cleanly
    end
    rethrow(ex);
  end
  loaded = ismodule(NAME);

  % A '.nmz' package was produced.
  assert_isequal(r.kind, 'c');
  assert_istrue(~isempty(r.package));
  assert_istrue(isfile(r.package));
  assert_istrue(endsWith(r.package, '.nmz'));

  % The publish result carries the registry entry, and the temp registry exists.
  assert_istrue(isstruct(r.publish));
  assert_istrue(isfield(r.publish, 'entry'));
  assert_isequal(r.publish.package, NAME);
  assert_istrue(r.publish.published);
  assert_istrue(isfile(registryFile));

  cleanup_publish(NAME, parent, oldRegistry);
  loaded = false;
catch ex
  if loaded
    try
      removemodule(NAME);
    catch
    end
  end
  cleanup_publish(NAME, parent, oldRegistry);
  rethrow(ex);
end
%=============================================================================
function cleanup_publish(name, parent, oldRegistry)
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
  setenv('NELSON_NMM_REGISTRY', oldRegistry);
  if isdir(parent)
    try
      rmdir(parent, 's');
    catch
    end
  end
end
%=============================================================================
function p = ngen_wrapp_fwd(p)
  p = strrep(p, '\', '/');
end
%=============================================================================
function exe = ngen_wrapp_locate_cmake()
  exe = '';
  [st, ~] = system('cmake --version');
  if st == 0
    exe = 'cmake';
    return
  end
  cand = 'C:/Program Files/CMake/bin/cmake.exe';
  if isfile(cand)
    exe = cand;
  end
end
%=============================================================================
function lib = ngen_wrapp_find_static_lib(buildDir)
  buildDir = strrep(buildDir, '\', '/');
  candidates = { ...
    [buildDir, '/Release/wrappub.lib'], ...
    [buildDir, '/wrappub.lib'], ...
    [buildDir, '/libwrappub.a'], ...
    [buildDir, '/Release/libwrappub.a'] };
  lib = '';
  for k = 1:numel(candidates)
    if isfile(candidates{k})
      lib = candidates{k};
      return
    end
  end
end
%=============================================================================
