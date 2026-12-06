%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen.gateway(FUNCTIONS, DESTINATION)
%   Generate the C/Fortran builtin and gateway sources (<name>Builtin.cpp,
%   <name>Builtin.hpp, Gateway.cpp) that wire native functions into a Nelson
%   builtin module. FUNCTIONS is one of:
%     - a struct array describing each function (the classic form), or
%     - a path to a single .json descriptor file, or
%     - a path to a directory of .json descriptor files (batch: every *.json is
%       decoded and concatenated, generalizing the SLICOT regeneration pattern).
%   DESTINATION is an existing target directory.
%
%   'EmitHelp' (logical, default false): when DESTINATION is a module layout
%   (it has builtin/cpp and builtin/include), also emit a help XML stub per
%   function under help/en_US/xml/<NELSON_NAME>.xml.
%   'EmitTests' (logical, default false): likewise emit a test skeleton per
%   function under tests/test_<NELSON_NAME>.m. Both default off so the standard
%   source output is unchanged.
%   'SmartTests' (logical, default false): a distinct, additive option that emits
%   a RICH property-based test per function under tests/test_<NELSON_NAME>.m
%   instead of the EmitTests skeleton. Once the module is built and loaded, each
%   such test actually CALLS the builtin to fuzz valid in-domain inputs (no
%   crash), assert the output class/shape invariants, and assert determinism
%   (same input -> isequaln). The EmitTests skeleton output is unchanged.
function gateway(NGEN_FUNCTIONS, NGEN_DESTINATION, opts)
  arguments
    NGEN_FUNCTIONS {ngen_mustBeFunctionsOrPath}
    NGEN_DESTINATION {ngen_mustBeExistingDirectory2}
    opts.EmitHelp (1,1) {mustBeNumericOrLogical} = false
    opts.EmitTests (1,1) {mustBeNumericOrLogical} = false
    opts.SmartTests (1,1) {mustBeNumericOrLogical} = false
  end
  % Resolve a struct array from a struct or from .json descriptor file(s), then
  % apply the same shape validation the struct form always enforced.
  NGEN_FUNCTIONS = ngen_resolve_function_descriptors(NGEN_FUNCTIONS);
  ngen_mustBeFunctionStruct(NGEN_FUNCTIONS);
  ngen_mustBeValidFunctionDefinitions(NGEN_FUNCTIONS);
  try
    have_module_subdirectories = isdir([NGEN_DESTINATION, '/builtin/cpp']) && isdir([NGEN_DESTINATION, '/builtin/include']);
    % Resolve the module's own SPDX license once so every generated builtin is
    % attributed to the target module (and its license), not to Nelson core.
    moduleLicenseId = ngen_gateway_license(NGEN_DESTINATION);
    len = length(NGEN_FUNCTIONS);
    for k = [1:len]
      if have_module_subdirectories
        filenameCppBuiltin = [NGEN_DESTINATION, '/builtin/cpp/', NGEN_FUNCTIONS(k).NELSON_NAME, 'Builtin.cpp'];
        filenameHeaderBuiltin = [NGEN_DESTINATION, '/builtin/include/', NGEN_FUNCTIONS(k).NELSON_NAME, 'Builtin.hpp'];
      else
        filenameCppBuiltin = [NGEN_DESTINATION, '/', NGEN_FUNCTIONS(k).NELSON_NAME, 'Builtin.cpp'];
        filenameHeaderBuiltin = [NGEN_DESTINATION, '/', NGEN_FUNCTIONS(k).NELSON_NAME, 'Builtin.hpp'];
      end
      ngen_txt_to_file(ngen_generate_builtin_hpp(NGEN_FUNCTIONS(k), moduleLicenseId), filenameHeaderBuiltin);
      ngen_txt_to_file(ngen_generate_builtin_cpp(NGEN_FUNCTIONS(k), moduleLicenseId), filenameCppBuiltin);
    end
    if have_module_subdirectories
      filenameCppGateway = [NGEN_DESTINATION, '/builtin/cpp/Gateway.cpp'];
    else
      filenameCppGateway = [NGEN_DESTINATION, '/', 'Gateway.cpp'];
    end
    ngen_txt_to_file(ngen_generate_gateway_cpp(NGEN_FUNCTIONS, moduleLicenseId), filenameCppGateway);
    % Optional per-builtin help stubs and test skeletons. Only meaningful for a
    % module layout; a bare/flat destination is left untouched so the standard
    % output is unchanged.
    if have_module_subdirectories && (logical(opts.EmitHelp) || logical(opts.EmitTests) || logical(opts.SmartTests))
      ngen_emit_help_and_tests(NGEN_FUNCTIONS, NGEN_DESTINATION, ...
        logical(opts.EmitHelp), logical(opts.EmitTests), logical(opts.SmartTests));
    end
    % Auto-wire the extra core-module include dirs + Visual Studio
    % ProjectReferences an INTERNAL builtin needs when its generated sources
    % #include a core header outside the template's fixed set. A no-op unless the
    % destination is an internal-builtin layout (builtin/c/*.vcxproj present), so
    % an external/flat destination stays byte-identical.
    ngen_wire_core_projectrefs(NGEN_DESTINATION);
  catch
    error_struct = lasterror();
    error(error_struct);
  end
end
%=============================================================================
function ngen_emit_help_and_tests(NGEN_FUNCTIONS, NGEN_DESTINATION, emitHelp, emitTests, smartTests)
  helpTemplate = [ngen_module_root(), '/templates/gateway_help'];
  testTemplate = [ngen_module_root(), '/templates/gateway_test'];
  helpDestDir = [NGEN_DESTINATION, '/help/en_US/xml'];
  testDestDir = [NGEN_DESTINATION, '/tests'];
  % Resolve the module SPDX license once so the generated help pages carry the
  % module's own <copyright> (SPDX id) instead of a placeholder.
  licenseId = ngen_gateway_license(NGEN_DESTINATION);
  for k = 1:length(NGEN_FUNCTIONS)
    name = NGEN_FUNCTIONS(k).NELSON_NAME;
    moduleName = NGEN_FUNCTIONS(k).MODULE_NAME;
    tokenNames = {'@NGEN_NAME@', '@NGEN_MODULE@', '@NGEN_LICENSE@'};
    tokenValues = {name, moduleName, licenseId};
    if emitHelp
      if ngen_has_descriptions(NGEN_FUNCTIONS(k))
        % Real param/return descriptions (captured by ngen.fromheader from a
        % Doxygen doc-comment) drive a fully filled help page.
        if ~isdir(helpDestDir)
          mkdir(helpDestDir);
        end
        ngen_txt_to_file(ngen_builtin_help_xml(NGEN_FUNCTIONS(k), licenseId), ...
          [helpDestDir, '/', name, '.xml']);
      else
        ngen_render_template(helpTemplate, helpDestDir, tokenNames, tokenValues);
      end
    end
    % SmartTests wins the test file when requested: a rich property-based test
    % that actually exercises the builtin. Otherwise EmitTests writes the
    % skeleton stub (unchanged historical output).
    if smartTests
      if ~isdir(testDestDir)
        mkdir(testDestDir);
      end
      ngen_txt_to_file(ngen_smart_test_for(NGEN_FUNCTIONS(k)), ...
        [testDestDir, '/test_', name, '.m']);
    elseif emitTests
      ngen_render_template(testTemplate, testDestDir, tokenNames, tokenValues);
    end
  end
end
%=============================================================================
% The module SPDX license id used as the <copyright> of the generated help
% pages. The module.json "license" wins; when the manifest is absent or carries
% no license, fall back to the configured ngen default ('License' key, settable
% with ngen.config) and finally to the scaffolding default. This mirrors how the
% scaffolding resolves the license (see ngen_metadata_tokens), so the license is
% configurable in every generation path.
function licenseId = ngen_gateway_license(moduleDir)
  licenseId = ngen_config_default('License', ngen_metadata_defaults().License);
  [manifest, ok] = ngen_read_manifest(moduleDir);
  if ok && isfield(manifest, 'license') && ~isempty(manifest.license)
    licenseId = char(manifest.license);
  end
end
%=============================================================================
