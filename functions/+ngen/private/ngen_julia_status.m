%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% st = ngen_julia_status()
%   Detect the Julia environment ngen.juliawrap relies on, WITHOUT any side
%   effect (no eval, no install). The Julia twin of ngen_python_status.
%
%   Returns a struct ST with fields:
%     julia_engine  true when the jlenv builtin is present (julia_engine built
%                   into this Nelson).
%     available     true when julia_engine is present AND a Julia interpreter is
%                   configured through jlenv (a valid Status and a real executable
%                   file on disk).
%     executable    the configured Julia executable (char), or ''.
%     version       the configured Julia version (char), or ''.
%     status        the jlenv Status (char), or ''.
function st = ngen_julia_status()
  st = struct('julia_engine', false, 'available', false, ...
    'executable', '', 'version', '', 'status', '');
  if exist('jlenv') == 0
    return
  end
  st.julia_engine = true;
  je = [];
  try
    je = jlenv();
  catch
    return
  end
  st.status = char(je.Status);
  st.executable = char(je.Executable);
  st.version = char(je.Version);
  okStatus = strcmp(st.status, 'NotLoaded') || strcmp(st.status, 'Loaded');
  st.available = okStatus && ~isempty(st.executable) && isfile(st.executable);
end
%=============================================================================
