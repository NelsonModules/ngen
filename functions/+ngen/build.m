%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% artifacts = ngen.build(MODULEDIR)
%   Detect the toolchain and compile a generated module or plugin rooted at the
%   existing directory MODULEDIR, closing the generate -> compile -> load loop.
%
%   The kind is auto-detected:
%     - a library.json with a non-empty "native" field  -> nflow plugin build
%       (cmake configure + build + install; the plugin lands next to
%       library.json);
%     - else a module.json with "builtin": true          -> builtin module build,
%       done like the generated builder.m: dlgeneratemake + dlmake from
%       Nelson's dynamic_link helpers (the Nelson macro dlgeneratemake
%       generates the CMakeLists.txt in build/; none is shipped in the
%       module). The gateway library is always
%       rebuilt and copied to builtin/ under the name addgateway resolves.
%       An optional external_libs.json (written by ngen.extension and
%       ngen.cppclass) adds third-party include directories and libraries;
%     - else ngen:nothingToBuild is raised.
%
%   A builtin module with no C/C++ source yet (a fresh scaffold) raises
%   ngen:nothingToBuildNoNativeSources. When the toolchain is absent (no cmake,
%   no configured compiler, or no Nelson SDK library) an error whose identifier
%   starts with ngen:toolchainNotFound is raised. Returns a cellstr of the
%   built artifact path(s) (optional output).
function varargout = build(NGEN_MODULE_DIR)
  arguments
    NGEN_MODULE_DIR {ngen_mustBeExistingDirectory}
  end
  moduleDir = ngen_fwd_slash(NGEN_MODULE_DIR);
  kind = ngen_detect_build_kind(moduleDir);
  % dlmake drives cmake too, so cmake is needed for both kinds.
  cmakeExe = ngen_locate_cmake();
  if isempty(cmakeExe)
    error('ngen:toolchainNotFoundCmakeWasNotFound', 'cmake was not found (neither on PATH nor at the standard Windows install location); cannot build.');
  end
  switch kind
    case 'builtin'
      artifacts = ngen_build_builtin(moduleDir);
    case 'nflow'
      root = ngen_fwd_slash(nelsonroot());
      artifacts = ngen_build_nflow(moduleDir, cmakeExe, root);
  end
  if nargout > 0
    varargout{1} = artifacts;
  end
end
%=============================================================================
