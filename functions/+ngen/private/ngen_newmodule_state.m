%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% out = ngen_newmodule_state('get')
% ngen_newmodule_state('set', DESTINATION)
%   Tiny persistent state for the ngen.newmodule wizard: remember the last
%   destination directory the user created into, so the next wizard opens
%   pre-filled. Stored as a small JSON file under the Nelson preferences
%   directory (falling back to tempdir()). Every access is guarded, so a missing
%   or unreadable state file simply yields an empty string and never throws.
function out = ngen_newmodule_state(op, value)
  if nargin < 2
    value = '';
  end
  out = '';
  path = ngen_newmodule_state_path();
  switch char(op)
    case 'get'
      if isfile(path)
        try
          s = jsondecode(fileread(path));
          if isstruct(s) && isfield(s, 'lastDestination')
            out = char(s.lastDestination);
          end
        catch
          out = '';
        end
      end
    case 'set'
      try
        s = struct('lastDestination', char(value));
        ngen_txt_to_file(jsonencode(s), path);
      catch
        % Best effort: a read-only prefs area must not break the wizard.
      end
    otherwise
      error('ngen:invalidArgumentNgenNewmoduleStateOp', 'ngen_newmodule_state: op must be ''get'' or ''set''.');
  end
end
%=============================================================================
function p = ngen_newmodule_state_path()
  base = tempdir();
  try
    d = prefdir();
    if ~isempty(d) && isdir(d)
      base = d;
    end
  catch
    base = tempdir();
  end
  p = [ngen_fwd_slash(base), '/ngen_newmodule_prefs.json'];
end
%=============================================================================
