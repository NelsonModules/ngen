%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen_mustBeHeaderSource(HEADERPATH)
%   Validator (usable inside an arguments block) for ngen.fromheader's first
%   argument. Accepts an existing file, an existing directory (parsed as every
%   *.h it contains), or a cellstr / string array of existing files. Raises the
%   public ngen:existingFileExpected identifier (kept stable so the single
%   -file contract is unchanged: a missing file still reports that id).
function ngen_mustBeHeaderSource(HEADERPATH)
  if iscellstr(HEADERPATH) || (isstring(HEADERPATH) && ~isscalar(HEADERPATH))
    items = cellstr(HEADERPATH);
    if isempty(items)
      error('ngen:existingFileExpectedExistingFileExpected', 'an existing file expected.');
    end
    for k = 1:numel(items)
      if ~isfile(items{k})
        error('ngen:existingFileExpectedExistingFileExpected', 'an existing file expected.');
      end
    end
    return
  end
  if ~(ischar(HEADERPATH) || isStringScalar(HEADERPATH))
    error('ngen:existingFileExpectedExistingFileExpected', 'an existing file expected.');
  end
  p = char(HEADERPATH);
  if isfile(p) || isdir(p)
    return
  end
  error('ngen:existingFileExpectedExistingFileExpected', 'an existing file expected.');
end
%=============================================================================
