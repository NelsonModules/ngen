%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% [descriptors, gatewayName] = ngen_discover_existing_builtins(GATEWAYCPP, INCDIR)
%   Reconstruct the set of builtins already present in a generated builtin
%   module. The authoritative source is the existing Gateway.cpp table (each row
%   yields the Nelson name, the C++ namespace, and the argout/argin counts); the
%   gateway name (module name) is read from its gatewayName declaration. Every
%   builtin/include/<name>Builtin.hpp that has no matching Gateway.cpp row is
%   picked up too (namespace parsed from the header, counts defaulting to 1/1),
%   so a header on disk is never lost. Returns a struct array of minimal
%   descriptors (see ngen_gateway_descriptor) and the discovered gateway name.
function [descriptors, gatewayName] = ngen_discover_existing_builtins(gatewayCpp, incDir)
  descriptors = struct([]);
  gatewayName = '';
  seen = {};
  if isfile(gatewayCpp)
    content = fileread(gatewayCpp);
    nameTok = regexp(content, 'gatewayName\s*=\s*L"([^"]*)"', 'tokens');
    if ~isempty(nameTok)
      gatewayName = nameTok{1}{1};
    end
    rows = regexp(content, '\{\s*"([^"]+)"\s*,\s*\(ptrBuiltin\)([A-Za-z0-9_:]+)\s*,\s*(\d+)\s*,\s*(\d+)\s*,\s*CPP_BUILTIN', 'tokens');
    for k = 1:numel(rows)
      name = rows{k}{1};
      cppFunc = rows{k}{2};
      nOut = str2double(rows{k}{3});
      nIn = str2double(rows{k}{4});
      ns = ngen_namespace_from_cppfunc(cppFunc);
      descriptors(end + 1) = ngen_gateway_descriptor(name, ns, gatewayName, nIn, nOut);
      seen{end + 1} = name;
    end
  end
  % Cross-check: any *Builtin.hpp without a Gateway.cpp row is still an existing
  % builtin. Parse its namespace from the header; counts are unknown, default to
  % a single input and a single output.
  if isdir(incDir)
    headers = dir([incDir, '/*Builtin.hpp']);
    for k = 1:numel(headers)
      hname = headers(k).name;
      if headers(k).isdir
        continue
      end
      base = hname(1:end-length('Builtin.hpp'));
      if isempty(base) || any(strcmp(seen, base))
        continue
      end
      hcontent = fileread([incDir, '/', hname]);
      nsTok = regexp(hcontent, 'namespace\s+([A-Za-z0-9_]+)Gateway\s*\{', 'tokens');
      if ~isempty(nsTok)
        ns = nsTok{1}{1};
      else
        ns = '';
      end
      descriptors(end + 1) = ngen_gateway_descriptor(base, ns, gatewayName, 1, 1);
      seen{end + 1} = base;
    end
  end
end
%=============================================================================
