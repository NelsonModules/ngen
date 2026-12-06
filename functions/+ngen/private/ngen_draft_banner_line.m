%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% line = ngen_draft_banner_line()
%   The single canonical first line of a DRAFT descriptor's function-level TODO
%   banner. Kept in one place so ngen_prototype_to_descriptor (which emits it)
%   and ngen_apply_directives (which recomputes the banner after resolving TODOs)
%   never drift apart.
function line = ngen_draft_banner_line()
  line = 'DRAFT generated from a C prototype: confirm every MODE and DIMENSION_* below.';
end
%=============================================================================
