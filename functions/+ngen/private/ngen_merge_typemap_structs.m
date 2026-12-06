%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% s = ngen_merge_typemap_structs(BASE, OVERRIDE)
%   Merge two typemap key->value structs. Every field of BASE is copied, then
%   every field of OVERRIDE is copied on top (OVERRIDE wins on a key clash). Used
%   to combine a Directives-file 'typemap' block (BASE) with the explicit
%   'Typemap' option (OVERRIDE), so an explicit option takes precedence.
function s = ngen_merge_typemap_structs(BASE, OVERRIDE)
  s = struct();
  if isstruct(BASE) && isscalar(BASE)
    f = fieldnames(BASE);
    for k = 1:numel(f)
      s.(f{k}) = BASE.(f{k});
    end
  end
  if isstruct(OVERRIDE) && isscalar(OVERRIDE)
    f = fieldnames(OVERRIDE);
    for k = 1:numel(f)
      s.(f{k}) = OVERRIDE.(f{k});
    end
  end
end
%=============================================================================
