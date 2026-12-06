%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ok = ngen_open_folder(DIRECTORY)
%   Open DIRECTORY in the operating-system file browser (winopen on Windows,
%   'open' on macOS, 'xdg-open' on Linux). Returns true on success. A missing
%   directory or an unavailable opener yields false; it never throws, so the
%   caller can offer the action and quietly degrade when it is not available.
function ok = ngen_open_folder(directory)
  ok = false;
  directory = char(directory);
  if isempty(directory) || ~isdir(directory)
    return
  end
  try
    if ispc()
      winopen(directory);
      ok = true;
    elseif ismac()
      status = system(['open "', directory, '"']);
      ok = (status == 0);
    elseif isunix()
      status = system(['xdg-open "', directory, '"']);
      ok = (status == 0);
    end
  catch
    ok = false;
  end
end
%=============================================================================
