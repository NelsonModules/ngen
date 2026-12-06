%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% keys = ngen_config_known_keys()
%   The recognised ngen configuration keys. These are the values the scaffolding
%   verbs prefill FROM the configuration when the caller did not pass them:
%     Author    default author line written into module.json / file headers.
%     License   default SPDX license id.
%     Nelson    default required Nelson version range (e.g. '>=2.0.0').
%     Kind      default module kind ('macro' or 'builtin').
%     Registry  default package registry URL used when publishing.
function keys = ngen_config_known_keys()
  keys = {'Author', 'License', 'Nelson', 'Kind', 'Registry'};
end
%=============================================================================
