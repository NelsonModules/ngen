%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% kind = ngen_todo_kind(TODO)
%   Classify one per-VARIABLE DRAFT TODO string into the review channel a
%   directive resolves, so a 'mode' directive clears only MODE ambiguity and a
%   'dimensions' directive clears only DIMENSION ambiguity on the same variable
%   (a non-const array carries both). Returns 'dimension', 'mode', 'type' or
%   'other'. DIMENSION cues win over MODE cues (a returned-pointer TODO mentions
%   both a shape and an output, and is cleared by binding the shape).
function kind = ngen_todo_kind(TODO)
  kind = 'other';
  t = lower(TODO);
  % The size/leading-dimension-driver suggestion is a MODE note (it advises MODE
  % local) even though it mentions an array DIMENSION, so it is matched first.
  if ngen_has(t, 'size/leading-dimension') || ngen_has(t, 'in_out') ...
      || ngen_has(t, 'in/out') || ngen_has(t, 'confirm input') ...
      || ngen_has(t, 'confirm string') || ngen_has(t, 'marshalling') ...
      || ngen_has(t, 'mode local')
    kind = 'mode';
    return
  end
  if ngen_has(t, 'dimension') || ngen_has(t, 'the shape') || ngen_has(t, 'extent') ...
      || ngen_has(t, 'element count') || ngen_has(t, 'ownership')
    kind = 'dimension';
    return
  end
  if ngen_has(t, 'platform-width') || ngen_has(t, 'defaulted to') ...
      || ngen_has(t, 'enum mapped') || ngen_has(t, 'dropped unknown')
    kind = 'type';
    return
  end
end
%=============================================================================
function tf = ngen_has(hay, needle)
  tf = ~isempty(strfind(hay, needle));
end
%=============================================================================
