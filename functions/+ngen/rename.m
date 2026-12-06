%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% renamed = ngen.rename(MODULEDIR, NEWNAME)
%   Rename the generated module rooted at MODULEDIR to NEWNAME: move the module
%   directory to <parent>/NEWNAME and update every internal reference to the old
%   module name, so the module keeps loading under the new name. Updated:
%     - module.json  (title and matching keywords);
%     - loader.m     (both the external addmodule(fileparts(...),'NAME') and the
%                     internal addmodule([... '/modules/' 'NAME'],'NAME') forms);
%     - etc/startup.m / etc/finish.m (modulepath('NAME',...) and addgateway);
%     - builder.m     (the quoted module name and its NAME_ local functions);
%     - functions/<old>_version.m (its modulepath('NAME') call; the file
%                     keeps its name);
%     - for a builtin module: the Gateway.cpp gateway name, and the module name /
%                     libnls<Cap>_builtin naming in a hand-written
%                     CMakeLists.txt when present (and the hand-maintained
%                     builtin/c/nls<Cap>_builtin.vcxproj + .filters when
%                     present, which are also renamed).
%   The generated builtin wrapper sources are NOT renamed: their names come from
%   each builtin's own NELSON_NAME, not from the module name.
%
%   NEWNAME must be a valid identifier. Renaming to a name whose target
%   directory already exists raises ngen:targetAlreadyExists. The
%   operation is anchor-checked and idempotent (renaming to the current name is
%   a no-op that still refreshes references). Returns the new module path.
function varargout = rename(NGEN_MODULEDIR, NGEN_NEWNAME)
  arguments
    NGEN_MODULEDIR {ngen_mustBeExistingDirectory}
    NGEN_NEWNAME {ngen_mustBeValidName}
  end
  moduleDir = ngen_fwd_slash(char(NGEN_MODULEDIR));
  while length(moduleDir) > 1 && strcmp(moduleDir(end), '/')
    moduleDir = moduleDir(1:end-1);
  end
  newName = char(NGEN_NEWNAME);
  oldName = ngen_module_name_of(moduleDir);
  parent = fileparts(moduleDir);
  if isempty(parent)
    parent = '.';
  end
  target = [ngen_fwd_slash(parent), '/', newName];
  if ~strcmp(oldName, newName)
    if isdir(target) || isfile(target)
      error('ngen:targetAlreadyExistsTargetModuleDirectoryAlready', 'target module directory already exists (will not overwrite).');
    end
    ngen_move_tree(moduleDir, target);
  end
  % Name token forms used across the generated files.
  oldCap = [upper(oldName(1)), oldName(2:end)];
  newCap = [upper(newName(1)), newName(2:end)];
  oldUpper = upper(oldName);
  newUpper = upper(newName);
  % module.json: title and any keyword equal to the module name.
  ngen_replace_in_file([target, '/module.json'], ...
    {['"', oldName, '"']}, {['"', newName, '"']});
  % .m boilerplate references the module name as a single-quoted literal.
  quotedOld = ['''', oldName, ''''];
  quotedNew = ['''', newName, ''''];
  ngen_replace_in_file([target, '/loader.m'], {quotedOld}, {quotedNew});
  ngen_replace_in_file([target, '/etc/startup.m'], {quotedOld}, {quotedNew});
  ngen_replace_in_file([target, '/etc/finish.m'], {quotedOld}, {quotedNew});
  % The sample version function reads module.json through modulepath('NAME').
  % Its file name is kept (it comes from the old name, like the builtins).
  ngen_replace_in_file([target, '/functions/', oldName, '_version.m'], {quotedOld}, {quotedNew});
  % builder.m: the quoted module name and its NAME_ local function prefix.
  ngen_replace_in_file([target, '/builder.m'], ...
    {quotedOld, [oldName, '_build_native_gateway'], [oldName, '_native_sources'], [oldName, '_external_libs']}, ...
    {quotedNew, [newName, '_build_native_gateway'], [newName, '_native_sources'], [newName, '_external_libs']});
  % Builtin-specific references.
  if isdir([target, '/builtin'])
    % Gateway name (module name) in the generated Gateway.cpp.
    ngen_replace_in_file([target, '/builtin/cpp/Gateway.cpp'], ...
      {['L"', oldName, '"']}, {['L"', newName, '"']});
    % A hand-written CMakeLists.txt at the module root, when present (the
    % builtin template has none: dlgeneratemake generates one in build/): the
    % libnls<Cap>_builtin library name, the <UPPER>_BUILTIN source-group
    % variable, the modules/<name>/ path and the bare module name.
    ngen_rename_build_file([target, '/CMakeLists.txt'], oldName, newName, oldCap, newCap, oldUpper, newUpper);
    % Hand-maintained Windows project (coremodule builtin profile), if present.
    ngen_rename_vcxproj(target, oldName, newName, oldCap, newCap, oldUpper, newUpper);
  end
  if nargout > 0
    varargout{1} = target;
  end
end
%=============================================================================
function ngen_rename_build_file(path, oldName, newName, oldCap, newCap, oldUpper, newUpper)
  if ~isfile(path)
    return
  end
  content = fileread(path);
  % Most specific first so a later, shorter pattern cannot corrupt an earlier
  % substitution.
  content = strrep(content, ['nls', oldCap, '_builtin'], ['nls', newCap, '_builtin']);
  content = strrep(content, [oldUpper, '_BUILTIN'], [newUpper, '_BUILTIN']);
  content = strrep(content, ['modules/', oldName, '/'], ['modules/', newName, '/']);
  % Bare module name used as the CMake target / project / module_name, matched
  % only on identifier boundaries so builtin source names (<name>_fooBuiltin)
  % are left untouched.
  content = regexprep(content, ['(?<![A-Za-z0-9_])', oldName, '(?![A-Za-z0-9_])'], newName);
  ngen_txt_to_file(content, path);
end
%=============================================================================
function ngen_rename_vcxproj(target, oldName, newName, oldCap, newCap, oldUpper, newUpper)
  cdir = [target, '/builtin/c'];
  if ~isdir(cdir)
    return
  end
  oldProj = [cdir, '/nls', oldCap, '_builtin.vcxproj'];
  newProj = [cdir, '/nls', newCap, '_builtin.vcxproj'];
  oldFilters = [oldProj, '.filters'];
  newFilters = [newProj, '.filters'];
  if isfile(oldProj) && ~strcmp(oldProj, newProj)
    movefile(oldProj, newProj);
  end
  if isfile(oldFilters) && ~strcmp(oldFilters, newFilters)
    movefile(oldFilters, newFilters);
  end
  ngen_rename_build_file(newProj, oldName, newName, oldCap, newCap, oldUpper, newUpper);
  ngen_rename_build_file(newFilters, oldName, newName, oldCap, newCap, oldUpper, newUpper);
end
%=============================================================================
