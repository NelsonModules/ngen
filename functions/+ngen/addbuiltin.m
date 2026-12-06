%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen.addbuiltin(MODULEDIR, FUNCTIONS)
%   Add one or more builtins to an EXISTING builtin module rooted at MODULEDIR
%   (a module layout with builtin/cpp and builtin/include). For every new
%   function this emits its <name>Builtin.cpp and <name>Builtin.hpp, then
%   REGENERATES builtin/cpp/Gateway.cpp for the UNION of the builtins already in
%   the module and the new ones, so the previously generated builtins are
%   preserved. The existing set (and the gateway/module name) is discovered by
%   scanning builtin/include/*Builtin.hpp and the current Gateway.cpp; the
%   module name falls back to module.json when no Gateway.cpp is present yet.
%
%   FUNCTIONS accepts the same struct-array / .json file / directory-of-.json
%   forms as ngen.gateway. A new function whose Nelson name clashes with an
%   existing builtin raises ngen:builtinAlreadyExists. A MODULEDIR that is
%   not a builtin module raises ngen:notABuiltinModule.
function addbuiltin(NGEN_MODULEDIR, NGEN_FUNCTIONS)
  arguments
    NGEN_MODULEDIR {ngen_mustBeExistingDirectory}
    NGEN_FUNCTIONS {ngen_mustBeFunctionsOrPath}
  end
  moduleDir = ngen_fwd_slash(char(NGEN_MODULEDIR));
  cppDir = [moduleDir, '/builtin/cpp'];
  incDir = [moduleDir, '/builtin/include'];
  if ~(isdir(cppDir) && isdir(incDir))
    error('ngen:notABuiltinModule', 'MODULEDIR is not a builtin module (missing builtin/cpp or builtin/include).');
  end
  newFunctions = ngen_resolve_function_descriptors(NGEN_FUNCTIONS);
  ngen_mustBeFunctionStruct(newFunctions);
  ngen_mustBeValidFunctionDefinitions(newFunctions);
  gatewayCpp = [cppDir, '/Gateway.cpp'];
  [existing, gatewayName] = ngen_discover_existing_builtins(gatewayCpp, incDir);
  if isempty(gatewayName)
    [manifest, ok] = ngen_read_manifest(moduleDir);
    if ok && isfield(manifest, 'title') && ~isempty(manifest.title)
      gatewayName = char(manifest.title);
    else
      gatewayName = char(newFunctions(1).MODULE_NAME);
    end
  end
  existingNames = {};
  for k = 1:numel(existing)
    existingNames{end + 1} = existing(k).NELSON_NAME;
  end
  % Name-clash guard before writing anything.
  for k = 1:numel(newFunctions)
    if any(strcmp(existingNames, newFunctions(k).NELSON_NAME))
      error('ngen:builtinAlreadyExists', 'a builtin named %s already exists in the module.', newFunctions(k).NELSON_NAME);
    end
  end
  try
    % Emit the new wrapper sources.
    for k = 1:numel(newFunctions)
      f = newFunctions(k);
      ngen_txt_to_file(ngen_generate_builtin_hpp(f), [incDir, '/', f.NELSON_NAME, 'Builtin.hpp']);
      ngen_txt_to_file(ngen_generate_builtin_cpp(f), [cppDir, '/', f.NELSON_NAME, 'Builtin.cpp']);
    end
    % Regenerate Gateway.cpp for the union: existing first (order preserved),
    % then the new builtins. All entries are normalized to the minimal
    % gateway descriptor so a single uniform struct array feeds the generator.
    unionDescriptors = existing;
    for k = 1:numel(newFunctions)
      f = newFunctions(k);
      if isfield(f, 'NELSON_NAMESPACE')
        ns = f.NELSON_NAMESPACE;
      else
        ns = '';
      end
      d = ngen_gateway_descriptor(f.NELSON_NAME, ns, gatewayName, ngen_nargin(f), ngen_nargout(f));
      if isempty(unionDescriptors)
        unionDescriptors = d;
      else
        unionDescriptors(end + 1) = d;
      end
    end
    ngen_txt_to_file(ngen_generate_gateway_cpp(unionDescriptors), gatewayCpp);
  catch
    error_struct = lasterror();
    error(error_struct);
  end
end
%=============================================================================
