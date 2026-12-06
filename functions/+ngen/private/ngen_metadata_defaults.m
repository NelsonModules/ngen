%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% meta = ngen_metadata_defaults()
%   The default prefilled-metadata option values shared by the scaffolding verbs
%   (ngen.module / ngen.blocklib / ngen.coremodule / ngen.extension). Author and
%   Description default to '' (meaning "unset": no author field is emitted and
%   the template's historical description is kept), so an omitted option leaves
%   the generated manifest byte-identical to previous ngen versions.
function meta = ngen_metadata_defaults()
  meta = struct();
  meta.Author = '';
  meta.License = 'LGPL-3.0-or-later';
  meta.Description = '';
  meta.Version = '1.0.0';
end
%=============================================================================
