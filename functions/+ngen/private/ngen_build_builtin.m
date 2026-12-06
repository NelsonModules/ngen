%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% artifacts = ngen_build_builtin(MODULEDIR)
%   Compile a generated builtin module the way its generated builder.m does:
%   Nelson's own dynamic_link helpers (dlgetnelsonincludes /
%   dlgetnelsonlibraries give the SDK, the Nelson macro dlgeneratemake
%   generates the CMakeLists.txt in MODULEDIR/build, dlmake compiles it). No
%   CMakeLists.txt is shipped in the module. Unlike builder.m, it always
%   rebuilds, even when the gateway library is already there.
%
%   Sources: every *.c / *.cpp under src/cpp and builtin/cpp. Includes: the
%   Nelson SDK set plus the module src/include and builtin/include (when they
%   exist) plus the "includes" of an optional external_libs.json. Libraries:
%   the Nelson SDK set plus the "libraries" of external_libs.json.
%
%   Returns the loadable gateway library path
%   (MODULEDIR/builtin/libnls<Module>_builtin.<ext>) as a 1x1 cellstr.
%
%   Raises ngen:nothingToBuildNoNativeSources when the module has no native
%   source yet, and ngen:toolchainNotFound* when no compiler or no Nelson SDK
%   library is available, so callers (and tests) can skip.
function artifacts = ngen_build_builtin(moduleDir)
  name = ngen_module_name_of(moduleDir);
  capName = [upper(name(1)), name(2:end)];
  libName = ['libnls', capName, '_builtin'];
  gatewayLib = [moduleDir, '/builtin/', libName, ngen_shared_lib_ext()];

  sources = ngen_builtin_native_sources(moduleDir);
  if isempty(sources)
    error('ngen:nothingToBuildNoNativeSources', 'nothing to build in "%s": no C/C++ source under src/cpp or builtin/cpp (run ngen.gateway first).', moduleDir);
  end
  if ~havecompiler()
    error('ngen:toolchainNotFoundNoCompiler', 'no C/C++ compiler is configured for Nelson; cannot build a builtin module.');
  end
  libraries = dlgetnelsonlibraries();
  libraries = libraries(:);
  % The SDK names may come without extension (the linker adds it).
  for k = 1:numel(libraries)
    lib = libraries{k};
    if ~isfile(lib) && ~isfile([lib, '.lib']) && ~isfile([lib, ngen_shared_lib_ext()])
      error('ngen:toolchainNotFoundNelsonLibrary', 'Nelson SDK library not found (%s); cannot build a builtin module.', libraries{k});
    end
  end

  includes = dlgetnelsonincludes();
  includes = includes(:);
  for extra = {[moduleDir, '/src/include'], [moduleDir, '/builtin/include']}
    if isdir(extra{1})
      includes{end + 1, 1} = extra{1};
    end
  end
  [extIncs, extLibs] = ngen_read_external_libs(moduleDir);
  includes = [includes; extIncs];
  libraries = [libraries; extLibs];

  % Export macros follow the Nelson naming rule NLS<MODULE>_[BUILTIN_]EXPORTS.
  upperName = upper(name);
  defines = {['NLS', upperName, '_EXPORTS'], ['NLS', upperName, '_BUILTIN_EXPORTS']};

  buildDir = [moduleDir, '/build'];
  if ~isdir(buildDir)
    mkdir(buildDir);
  end
  [ok, msg] = dlgeneratemake(buildDir, libName, sources, includes, defines, libraries, 'Release');
  if ~ok
    error('ngen:buildFailedGenerateMake', 'dlgeneratemake failed for the builtin module "%s": %s', name, ngen_msg_text(msg));
  end
  [ok, msg] = dlmake(buildDir);
  if ~ok
    error('ngen:buildFailedMake', 'dlmake failed for the builtin module "%s": %s', name, ngen_msg_text(msg));
  end

  % Copy the built library to builtin/, the place addgateway loads it from.
  built = '';
  for candidate = {[buildDir, '/', libName, ngen_shared_lib_ext()], ...
      [buildDir, '/Release/', libName, ngen_shared_lib_ext()]}
    if isfile(candidate{1})
      built = candidate{1};
      break
    end
  end
  if isempty(built)
    error('ngen:buildArtifactMissingBuildFinishedButGateway', 'build finished but the gateway library was not found in %s.', buildDir);
  end
  copyfile(built, gatewayLib, 'f');
  if ~isfile(gatewayLib)
    error('ngen:buildArtifactMissingBuildFinishedButGateway', 'build finished but the gateway library was not found: %s', gatewayLib);
  end
  artifacts = {gatewayLib};
end
%=============================================================================
function sources = ngen_builtin_native_sources(moduleDir)
  sources = {};
  for sub = {'/src/cpp/', '/builtin/cpp/'}
    for ext = {'*.cpp', '*.c'}
      entries = dir([moduleDir, sub{1}, ext{1}]);
      for k = 1:numel(entries)
        sources{end + 1, 1} = [moduleDir, sub{1}, entries(k).name];
      end
    end
  end
end
%=============================================================================
function [incs, libs] = ngen_read_external_libs(moduleDir)
  incs = cell(0, 1);
  libs = cell(0, 1);
  extFile = [moduleDir, '/external_libs.json'];
  if ~isfile(extFile)
    return
  end
  info = jsondecode(fileread(extFile));
  if isfield(info, 'includes')
    incs = ngen_as_column_cellstr(info.includes);
  end
  if isfield(info, 'libraries')
    libs = ngen_as_column_cellstr(info.libraries);
  end
end
%=============================================================================
function c = ngen_as_column_cellstr(v)
  if isempty(v)
    c = cell(0, 1);
  elseif ischar(v)
    c = {v};
  else
    c = cellstr(v);
    c = c(:);
  end
end
%=============================================================================
function txt = ngen_msg_text(msg)
  if iscell(msg)
    txt = strjoin(msg(:)', char(10));
  else
    txt = char(msg);
  end
end
%=============================================================================
