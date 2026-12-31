%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% artifacts = ngen_build_nflow(MODULEDIR, CMAKEEXE, ROOT)
%   Configure, build and install a generated nflow block plugin using the
%   plugin's shipped CMakeLists.txt (parameterized by NELSON_ROOT). The install
%   step copies the shared library next to library.json so a plugin scan dir
%   finds it. Returns the plugin library path as a 1x1 cellstr.
%
%   Raises ngen:toolchainNotFound when the nflow_blocks import library is
%   absent, so callers (and tests) can skip.
function artifacts = ngen_build_nflow(moduleDir, cmakeExe, root)
  % Ask Nelson for the SDK: installed Linux/macOS layouts differ from the source tree.
  libs = dlgetnflowlibraries();
  [libDir, ~, ~] = fileparts(libs{1});
  implib = strrep([libDir, '/', ngen_import_lib_name('Nflow_blocks')], '\', '/');
  includeDirs = strrep(strjoin(dlgetnflowincludes(), ';'), '\', '/');
  if ~isfile(implib)
    error('ngen:toolchainNotFoundNflowBlocksImportLibrary', 'nflow_blocks import library not found (%s); cannot build an nflow plugin. Build Nelson first.', implib);
  end
  buildDir = [moduleDir, '/build'];
  cfg = ['"', cmakeExe, '" -S "', moduleDir, '" -B "', buildDir, ...
    '" -DNELSON_ROOT="', root, '" -DNELSON_NFLOW_LIBRARY="', implib, ...
    '" -DNELSON_INCLUDE_DIRS="', includeDirs, '"'];
  if ispc()
    cfg = [cfg, ' -A x64'];
  end
  ngen_run_build_step(cfg, 'cmake configure (nflow plugin)');
  ngen_run_build_step(['"', cmakeExe, '" --build "', buildDir, '" --config Release'], ...
    'cmake build (nflow plugin)');
  ngen_run_build_step(['"', cmakeExe, '" --install "', buildDir, '" --config Release'], ...
    'cmake install (nflow plugin)');
  name = ngen_module_name_of(moduleDir);
  nativeLib = ngen_resolve_native_lib(moduleDir, name);
  if isempty(nativeLib)
    error('ngen:buildArtifactMissingBuildFinishedButPlugin', 'build finished but the plugin library was not found next to library.json in: %s', moduleDir);
  end
  artifacts = {nativeLib};
end
%=============================================================================
function lib = ngen_resolve_native_lib(libdir, name)
  lib = '';
  cands = { ...
    [libdir, '/', name, '.dll'], ...
    [libdir, '/', name, '.so'], ...
    [libdir, '/', name, '.dylib'], ...
    [libdir, '/lib', name, '.so'], ...
    [libdir, '/lib', name, '.dylib'] };
  for k = 1:numel(cands)
    if isfile(cands{k})
      lib = cands{k};
      return
    end
  end
end
%=============================================================================
