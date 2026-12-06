%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% s = ngen_first_line(txt)
%   Return the first line of TXT (everything up to the first newline). Used to
%   keep a multi-line 'pip install' error down to a single reported line.
function s = ngen_first_line(txt)
  s = char(txt);
  nl = find(s == char(10), 1, 'first');
  if ~isempty(nl)
    s = s(1:nl - 1);
  end
end
%=============================================================================
