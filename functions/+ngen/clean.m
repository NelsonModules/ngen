%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% removed = ngen.clean(MODULEDIR)
% removed = ngen.clean(MODULEDIR, 'DryRun', true)
%   Remove the BUILD ARTIFACTS of a generated module rooted at MODULEDIR and
%   return a cellstr of the paths removed (forward-slashed, absolute).
%
%   ngen.clean deletes only what a build produces - never sources or the
%   generated tracked files. Removed:
%     - the cmake out-of-source build tree(s) and the MSBuild output trees:
%       build/, builds/, bin/, x64/, Win32/, Debug/, Release/, CMakeFiles/,
%       CMakeScripts/, _deps/ and .vs/ (removed whole, wherever they appear);
%     - object / linker / compiler byproducts by extension: .o .obj .lo .slo .a
%       .la .so (and .so.*) .dylib .dll .lib .exp .pdb .ilk .idb .gch .pch, and
%       the MSBuild / VS noise .tlog .log .lastbuildstate .user .suo .opendb and
%       *.VC.db (e.g. the builtin/c/*.obj/*.tlog/*.pdb/*.exp/*.lib byproducts and
%       the compiled builtin/libnls<Module>_builtin.<ext> gateway);
%     - the cmake caches CMakeCache.txt, cmake_install.cmake, CTestTestfile.cmake
%       and install_manifest.txt.
%   These are exactly the categories the module's own .gitignore marks as build
%   output.
%
%   NEVER removed: the source and generated TRACKED files - module.json,
%   library.json, loader.m, builder.m, CMakeLists.txt, the generated Gateway.cpp,
%   and the whole functions/, help/, tests/, etc/ and .github/ subtrees (they are
%   never descended into, so nothing inside them is ever deleted).
%
%   'DryRun' (logical, default false): remove nothing; return the paths that
%   WOULD be removed. With no output, a summary is printed instead of returning
%   the list.
function varargout = clean(NGEN_MODULEDIR, opts)
  arguments
    NGEN_MODULEDIR {ngen_mustBeExistingDirectory}
    opts.DryRun (1,1) {mustBeNumericOrLogical} = false
  end
  moduleDir = ngen_fwd_slash(char(NGEN_MODULEDIR));
  dryRun = logical(opts.DryRun);
  removed = ngen_clean_walk(moduleDir, {}, dryRun);
  if nargout > 0
    varargout{1} = removed;
    return
  end
  ngen_clean_print(removed, dryRun);
end
%=============================================================================
% Recursively collect (and, unless DRYRUN, remove) the build artifacts under
% DIRPATH, appending to REMOVED. An artifact directory is removed whole and not
% descended into; a source/doc subtree is never descended into.
function removed = ngen_clean_walk(dirPath, removed, dryRun)
  entries = dir(dirPath);
  for k = 1:numel(entries)
    name = entries(k).name;
    if strcmp(name, '.') || strcmp(name, '..')
      continue
    end
    full = [dirPath, '/', name];
    if entries(k).isdir
      if ngen_clean_is_source_tree(name)
        % Never descend into a source/doc subtree.
        continue
      end
      if ngen_clean_is_artifact_dir(name)
        removed{end + 1} = full;
        if ~dryRun
          rmdir(full, 's');
        end
        continue
      end
      removed = ngen_clean_walk(full, removed, dryRun);
    else
      if ngen_clean_is_artifact_file(name)
        removed{end + 1} = full;
        if ~dryRun
          delete(full);
        end
      end
    end
  end
end
%=============================================================================
% Source / documentation subtrees that hold no build artifacts and must never be
% touched or descended into.
function tf = ngen_clean_is_source_tree(name)
  tf = any(strcmp(name, {'functions', 'help', 'tests', 'etc', '.github', '.git'}));
end
%=============================================================================
% A directory whose whole contents are build output (removed wholesale). The
% comparison is case-insensitive so Debug/Release/Win32 variants are caught.
function tf = ngen_clean_is_artifact_dir(name)
  lname = lower(name);
  tf = any(strcmp(lname, {'build', 'builds', 'bin', 'x64', 'win32', ...
    'debug', 'release', 'cmakefiles', 'cmakescripts', '_deps', '.vs'}));
end
%=============================================================================
% A single build-byproduct file (by extension or exact cmake-cache name).
function tf = ngen_clean_is_artifact_file(name)
  % Exact cmake / cache file names.
  if any(strcmp(name, {'CMakeCache.txt', 'cmake_install.cmake', ...
      'CTestTestfile.cmake', 'install_manifest.txt'}))
    tf = true;
    return
  end
  % A versioned shared object (libfoo.so.1.2) or a Visual Studio browse db.
  if ~isempty(regexp(name, '\.so\.[0-9]', 'once')) || ...
      ~isempty(regexp(name, '\.VC\.db$', 'once'))
    tf = true;
    return
  end
  [~, ~, ext] = fileparts(name);
  ext = lower(ext);
  tf = any(strcmp(ext, {'.o', '.obj', '.lo', '.slo', '.a', '.la', '.so', ...
    '.dylib', '.dll', '.lib', '.exp', '.pdb', '.ilk', '.idb', '.gch', '.pch', ...
    '.tlog', '.log', '.lastbuildstate', '.user', '.suo', '.opendb'}));
end
%=============================================================================
function ngen_clean_print(removed, dryRun)
  if dryRun
    prefix = 'would remove';
  else
    prefix = 'removed';
  end
  fprintf('ngen.clean: %s %d build artifact(s).\n', prefix, numel(removed));
  for k = 1:numel(removed)
    fprintf('  %s\n', removed{k});
  end
end
%=============================================================================
