%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% c = ngen_as_cellstr(VALUE)
%   Normalize a text-ish VALUE (char row, string scalar/array, cellstr, or an
%   empty [] / '' / {} / string.empty) into a plain cellstr of char rows,
%   dropping empty entries. Used by ngen.extension to accept 'Library' and
%   'IncludeDir' as a single path or a list of paths interchangeably.
function c = ngen_as_cellstr(VALUE)
  c = {};
  if isempty(VALUE)
    return
  end
  if ischar(VALUE)
    c = {VALUE};
  elseif iscell(VALUE)
    for k = 1:numel(VALUE)
      c{end + 1} = char(VALUE{k});
    end
  elseif isstring(VALUE)
    for k = 1:numel(VALUE)
      c{end + 1} = char(VALUE(k));
    end
  else
    c = {char(VALUE)};
  end
  kept = {};
  for k = 1:numel(c)
    if ~isempty(c{k})
      kept{end + 1} = c{k};
    end
  end
  c = kept;
end
%=============================================================================
