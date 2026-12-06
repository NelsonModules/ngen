%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% tf = ngen_has_descriptions(NGEN_FUNCTION)
%   True when a descriptor carries any human description captured from a
%   doc-comment: a function-level DESCRIPTION / RETURN_DESCRIPTION, or a
%   per-VARIABLE DESCRIPTION. Used by ngen.gateway 'EmitHelp' to decide whether
%   to render a rich help page (real descriptions) or the placeholder template.
function tf = ngen_has_descriptions(NGEN_FUNCTION)
  tf = true;
  if isfield(NGEN_FUNCTION, 'DESCRIPTION') && ischar(NGEN_FUNCTION.DESCRIPTION) ...
      && ~isempty(NGEN_FUNCTION.DESCRIPTION)
    return
  end
  if isfield(NGEN_FUNCTION, 'RETURN_DESCRIPTION') && ischar(NGEN_FUNCTION.RETURN_DESCRIPTION) ...
      && ~isempty(NGEN_FUNCTION.RETURN_DESCRIPTION)
    return
  end
  if isfield(NGEN_FUNCTION, 'VARIABLES')
    vars = NGEN_FUNCTION.VARIABLES;
    for k = 1:numel(vars)
      if isfield(vars(k), 'DESCRIPTION') && ~isempty(vars(k).DESCRIPTION)
        return
      end
    end
  end
  tf = false;
end
%=============================================================================
