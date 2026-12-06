%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% tf = ngen_has_libclang()
%   True when clang.cindex imports AND the libclang native library actually loads
%   (Index.create() dlopen's it). The import alone is not enough - the wheel could
%   be present without a loadable native library - so both are checked here. A
%   pure detection: it only imports, never installs. Shared by ngen_clang_preflight
%   and ngen.provision so both agree on whether the C++ backend is ready.
function tf = ngen_has_libclang()
  tf = true;
  try
    pyrun(["import clang.cindex"; "clang.cindex.Index.create()"]);
  catch
    tf = false;
  end
end
%=============================================================================
