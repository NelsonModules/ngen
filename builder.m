%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
MODULE_NAME = 'ngen';
%=============================================================================
if ismodule(MODULE_NAME)
  error(sprintf(_('Module ''%s'' already loaded.'), MODULE_NAME));
end
%=============================================================================
% ngen is a pure Nelson (.m) module: no native code to compile. The build only
% resolves dependencies, regenerates the loader and builds the help.
fprintf(_('Building ''%s'' dependencies.\n'), MODULE_NAME);
nmm_build_dependencies(fileparts(nfilename('fullpath')));
%=============================================================================
fprintf(_('Building ''%s'' loader.\n'), MODULE_NAME);
nmm_build_loader(MODULE_NAME, fileparts(nfilename('fullpath')));
%=============================================================================
nmm_build_help(MODULE_NAME, fileparts(nfilename('fullpath')));
%=============================================================================
clear('MODULE_NAME');
%=============================================================================
