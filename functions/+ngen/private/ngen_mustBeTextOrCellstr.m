%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen_mustBeTextOrCellstr(VALUE)
%   Validator (usable inside an arguments block) that accepts a character
%   vector, a string, a cellstr, or an empty value ([] / '' / {}). Raises the
%   public ngen:invalidTextList identifier so ngen.extension has a stable
%   contract for its 'Library' / 'IncludeDir' path options.
function ngen_mustBeTextOrCellstr(VALUE)
  if isempty(VALUE)
    return
  end
  if ischar(VALUE) || isstring(VALUE)
    return
  end
  if iscell(VALUE)
    for k = 1:numel(VALUE)
      if ~(ischar(VALUE{k}) || isStringScalar(VALUE{k}))
        error('ngen:invalidTextList', 'a character vector, a string, or a cell of character vectors expected.');
      end
    end
    return
  end
  error('ngen:invalidTextList', 'a character vector, a string, or a cell of character vectors expected.');
end
%=============================================================================
