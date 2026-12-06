%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% s = ngen_builtin_artifacts(MODULEDIR)
%   Locate the generated builtin/gateway artifacts of a module and reconstruct
%   the builtin descriptor set from what is on disk. Shared by ngen.diff (which
%   regenerates and compares the content) and ngen.status (which compares the
%   modification times). Returns a struct:
%     .isBuiltin    true when a Gateway.cpp is present (module or flat layout).
%     .flat         true for a flat destination (Gateway.cpp at the root),
%                   false for a module layout (builtin/cpp + builtin/include).
%     .gatewayCpp   absolute path to Gateway.cpp ('' when none).
%     .incDir       absolute path of the builtin include directory.
%     .cppDir       absolute path of the builtin source directory.
%     .descriptors  struct array of the discovered builtins (see
%                   ngen_discover_existing_builtins).
%     .gatewayName  the module name read from the gateway table.
%     .headers      cellstr of the existing <name>Builtin.hpp absolute paths.
%     .sources      cellstr of the existing <name>Builtin.cpp absolute paths.
function s = ngen_builtin_artifacts(moduleDir)
  moduleDir = ngen_fwd_slash(char(moduleDir));
  s = struct();
  s.isBuiltin = false;
  s.flat = false;
  s.gatewayCpp = '';
  s.incDir = '';
  s.cppDir = '';
  s.descriptors = struct([]);
  s.gatewayName = '';
  s.headers = {};
  s.sources = {};

  moduleGateway = [moduleDir, '/builtin/cpp/Gateway.cpp'];
  flatGateway = [moduleDir, '/Gateway.cpp'];
  if isfile(moduleGateway)
    s.gatewayCpp = moduleGateway;
    s.cppDir = [moduleDir, '/builtin/cpp'];
    s.incDir = [moduleDir, '/builtin/include'];
    s.flat = false;
    s.isBuiltin = true;
  elseif isfile(flatGateway)
    s.gatewayCpp = flatGateway;
    s.cppDir = moduleDir;
    s.incDir = moduleDir;
    s.flat = true;
    s.isBuiltin = true;
  else
    return
  end

  [s.descriptors, s.gatewayName] = ngen_discover_existing_builtins(s.gatewayCpp, s.incDir);

  if isdir(s.incDir)
    hh = dir([s.incDir, '/*Builtin.hpp']);
    for k = 1:numel(hh)
      if ~hh(k).isdir
        s.headers{end + 1} = ngen_fwd_slash([s.incDir, '/', hh(k).name]);
      end
    end
  end
  if isdir(s.cppDir)
    cc = dir([s.cppDir, '/*Builtin.cpp']);
    for k = 1:numel(cc)
      if ~cc(k).isdir
        s.sources{end + 1} = ngen_fwd_slash([s.cppDir, '/', cc(k).name]);
      end
    end
  end
end
%=============================================================================
