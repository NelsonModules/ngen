%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% dir = ngen_macro_package_dir(MODULEDIR, FUNCTIONSDIR)
%   Resolve the directory under FUNCTIONSDIR where a new macro function file
%   should be written. When the module uses a package layout (a single
%   FUNCTIONSDIR/+PKG subdirectory), that package directory is returned so the
%   function joins the package; a package named after the module is preferred
%   when several exist. Otherwise the flat FUNCTIONSDIR is returned.
function d = ngen_macro_package_dir(moduleDir, functionsDir)
  moduleName = ngen_module_name_of(moduleDir);
  preferred = [functionsDir, '/+', moduleName];
  if isdir(preferred)
    d = preferred;
    return
  end
  entries = dir(functionsDir);
  packages = {};
  for k = 1:numel(entries)
    nm = entries(k).name;
    if entries(k).isdir && ~isempty(nm) && nm(1) == '+'
      packages{end + 1} = nm;
    end
  end
  if numel(packages) == 1
    d = [functionsDir, '/', packages{1}];
  else
    d = functionsDir;
  end
end
%=============================================================================
