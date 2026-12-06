%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% created = ngen.coremodule(NAME, NELSON_ROOT)
% created = ngen.coremodule(NAME, NELSON_ROOT, 'Kind', 'macro' | 'builtin', 'Core', true | false)
%   Scaffold a new INTERNAL Nelson module named NAME inside the Nelson source
%   tree rooted at NELSON_ROOT (a directory that contains modules/CMakeLists.txt)
%   and wire it into the Nelson build. Unlike ngen.module (which produces a
%   self-contained, external module), the module generated here lives in
%   NELSON_ROOT/modules/NAME and uses the internal boilerplate that core modules
%   use:
%     - loader.m       : addmodule([nelsonroot() '/modules/' 'NAME'], 'NAME')
%     - etc/startup.m  : addpath(modulepath('NAME', 'functions'), '-frozen')
%                        (builtin also: addgateway(modulepath('NAME','builtin'),'NAME'))
%     - etc/finish.m   : rmpath(modulepath('NAME', 'functions'))
%   and it edits the four authoritative build files (modules/CMakeLists.txt,
%   CMake/OptionsConfig.cmake, modules/modules.m.in, modules/modules.iss).
%
%   'Kind' selects the profile (default 'macro'):
%     'macro'   a pure-.m internal module.
%     'builtin' an internal module with a C++ builtin layer; a sample builtin
%               (NAME_sum) is generated with ngen.gateway and a hand-maintained
%               Windows project (nlsNAME_builtin.vcxproj + .filters) is emitted.
%   'Core' (default false): true wires the module as a core (always-built)
%   module; false wires it as an optional module (WITHOUT_<NAME>_MODULE gated).
%   'Author' (default ''): when non-empty, add an "author" field to module.json.
%   'License' (default 'LGPL-3.0-or-later'): SPDX license id written to
%   module.json and the generated file-header SPDX lines.
%   'Description' (default the template text): the module.json "description".
%   'Version' (default '1.0.0'): the module.json "version".
%
%   Returns the created module path NELSON_ROOT/modules/NAME.
function varargout = coremodule(NGEN_NAME, NELSON_ROOT, opts)
  arguments
    NGEN_NAME {ngen_mustBeValidName}
    NELSON_ROOT {ngen_mustBeNelsonTree}
    opts.Kind {ngen_mustBeKind} = 'macro'
    opts.Core (1,1) {mustBeNumericOrLogical} = false
    opts.Force (1,1) {mustBeNumericOrLogical} = false
    opts.DryRun (1,1) {mustBeNumericOrLogical} = false
    opts.TemplateDir {ngen_mustBeOptionalTemplateDir} = ''
    opts.Author {ngen_mustBeMetaText} = ''
    opts.License {ngen_mustBeSpdxLicense} = ''
    opts.Description {ngen_mustBeMetaText} = ''
    opts.Version {ngen_mustBeVersion} = ''
  end
  kind = lower(char(opts.Kind));
  switch kind
    case 'macro'
      template = 'coremodule/macro';
    case 'builtin'
      template = 'coremodule/builtin';
  end
  isCore = logical(opts.Core);
  isForce = logical(opts.Force);
  isDryRun = logical(opts.DryRun);
  NGEN_NAME = char(NGEN_NAME);
  NELSON_ROOT = char(NELSON_ROOT);
  target = [NELSON_ROOT, '/modules/', NGEN_NAME];
  % Compute template tokens.
  nameCap = [upper(NGEN_NAME(1)), NGEN_NAME(2:end)];
  nameUpper = upper(NGEN_NAME);
  projectGuid = ['{', upper(createGUID()), '}'];
  tokenNames = {'@NGEN_NAME@', '@NGEN_NAME_CAP@', '@NGEN_NAME_UPPER@', '@NGEN_PROJECT_GUID@'};
  tokenValues = {NGEN_NAME, nameCap, nameUpper, projectGuid};
  % Prefilled metadata tokens (manifest fields + file-header SPDX). Appended for
  % the render call only; they do not appear in path components, so the DryRun
  % path planning (which uses the base tokens) is unchanged.
  meta = ngen_meta_from_opts(opts);
  [metaNames, metaValues] = ngen_metadata_tokens(meta, template);
  renderTokenNames = [tokenNames, metaNames];
  renderTokenValues = [tokenValues, metaValues];
  templateDir = ngen_resolve_template_dir(template, char(opts.TemplateDir));
  isBuiltin = strcmp(kind, 'builtin');
  if isDryRun
    % Write nothing: report the module-tree paths that WOULD be created.
    planned = ngen_plan_template_paths(templateDir, target, tokenNames, tokenValues);
    if isBuiltin
      planned{end + 1} = ngen_fwd_slash([target, '/builtin/include']);
      planned{end + 1} = ngen_fwd_slash([target, '/builtin/cpp']);
      planned{end + 1} = ngen_fwd_slash([target, '/builtin/include/', NGEN_NAME, '_sumBuiltin.hpp']);
      planned{end + 1} = ngen_fwd_slash([target, '/builtin/cpp/', NGEN_NAME, '_sumBuiltin.cpp']);
      planned{end + 1} = ngen_fwd_slash([target, '/builtin/cpp/Gateway.cpp']);
    end
    % The standard hygiene files this verb also emits.
    planned = [planned(:); ngen_hygiene_planned(target, meta)'];
    if nargout > 0
      varargout{1} = planned;
    end
    return
  end
  if isdir(target) || isfile(target)
    if isForce
      if isdir(target)
        rmdir(target, 's');
      else
        delete(target);
      end
    else
      error('ngen:targetAlreadyExistsTargetModuleDirectoryAlready', 'target module directory already exists (will not overwrite).');
    end
  end
  % Idempotency guard: refuse to wire a module name that is already registered.
  % With 'Force', tolerate it: the build-file wiring below is idempotent and
  % anchor-verified, so re-running is safe.
  if ~isForce && ngen_internal_module_is_wired(NELSON_ROOT, NGEN_NAME)
    error('ngen:alreadyWired', 'A module with this name is already wired into the Nelson build.');
  end
  mkdir(target);
  ngen_render_template(templateDir, target, renderTokenNames, renderTokenValues);
  if isBuiltin
    if ~isdir([target, '/builtin/include'])
      mkdir([target, '/builtin/include']);
    end
    if ~isdir([target, '/builtin/cpp'])
      mkdir([target, '/builtin/cpp']);
    end
    % Generate the sample builtin + gateway sources with ngen.gateway (modern
    % ArrayOf API). The native symbol 'sum' is provided by the generated
    % NAME_sum.c stub next to them.
    NGEN_FUNCTION = struct();
    NGEN_FUNCTION.NELSON_NAME = [NGEN_NAME, '_sum'];
    NGEN_FUNCTION.NELSON_NAMESPACE = nameCap;
    NGEN_FUNCTION.MODULE_NAME = NGEN_NAME;
    NGEN_FUNCTION.SYMBOL = 'sum';
    NGEN_FUNCTION.LANGUAGE = 'c';
    NGEN_FUNCTION.VARIABLES = struct([]);
    NGEN_FUNCTION.VARIABLES(1).NAME = 'A';
    NGEN_FUNCTION.VARIABLES(1).TYPE = 'integer';
    NGEN_FUNCTION.VARIABLES(1).MODE = 'input';
    NGEN_FUNCTION.VARIABLES(2).NAME = 'B';
    NGEN_FUNCTION.VARIABLES(2).TYPE = 'integer';
    NGEN_FUNCTION.VARIABLES(2).MODE = 'input';
    NGEN_FUNCTION.VARIABLES(3).NAME = 'OUTPUT';
    NGEN_FUNCTION.VARIABLES(3).TYPE = 'integer';
    NGEN_FUNCTION.VARIABLES(3).MODE = 'output';
    ngen.gateway(NGEN_FUNCTION, target);
    % Auto-wire any extra core-module include dirs + ProjectReferences the
    % generated builtin sources require into the emitted Windows project (a
    % no-op when the sources only include headers the template already carries).
    % ngen.gateway also performs this scan; the explicit call keeps the behavior
    % local and idempotent should the source set change later.
    ngen_wire_core_projectrefs(target);
  end
  % Emit LICENSE / CHANGELOG.md / .gitignore / .editorconfig / CI workflow so
  % the scaffolded module is immediately publishable.
  ngen_scaffold_hygiene(target, meta, template);
  % Wire NAME into the four authoritative build files (idempotent,
  % anchor-verified). This is the cross-platform authoritative build.
  ngen_wire_internal_module(NELSON_ROOT, NGEN_NAME, isCore, isBuiltin);
  % The hand-maintained Windows solution (NelSon.sln) is NOT edited here: safe
  % GUID surgery on the BOM/CRLF .sln is too fragile to do reliably. The
  % vcxproj + .filters are generated; adding the one .sln reference is a manual
  % one-step action (flagged to the caller for the builtin profile).
  if isBuiltin && isfile([NELSON_ROOT, '/NelSon.sln'])
    disp(['ngen.coremodule: add modules/', NGEN_NAME, '/builtin/c/nls', nameCap, ...
      '_builtin.vcxproj (GUID ', projectGuid, ') to NelSon.sln via Visual Studio ', ...
      '(File > Add > Existing Project); the cross-platform CMake build is already wired.']);
  end
  created = target;
  if nargout > 0
    varargout{1} = created;
  end
end
%=============================================================================
