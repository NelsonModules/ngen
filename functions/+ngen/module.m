%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% created = ngen.module(NAME, DESTINATION)
% created = ngen.module(NAME, DESTINATION, 'Kind', 'macro')
% created = ngen.module(NAME, DESTINATION, 'Kind', 'builtin')
% created = ngen.module(..., 'Force', true)
% planned = ngen.module(..., 'DryRun', true)
%   Scaffold a new Nelson module named NAME under the existing directory
%   DESTINATION. 'Kind' selects the profile:
%     'macro'   (default) a pure-.m Nelson module.
%     'builtin' a Nelson module with an (empty) C++ builtin layer, to be
%               filled with ngen.gateway(FUNCTIONS, '<module>').
%   'Force' (default false): overwrite DESTINATION/NAME when it already exists
%           (remove + regenerate) instead of raising targetAlreadyExists.
%   'DryRun' (default false): write nothing; return a cellstr of the paths that
%           WOULD be created.
%   'Author' (default ''): when non-empty, add an "authors" field to module.json.
%   'License' (default 'LGPL-3.0-or-later'): SPDX license id written to
%           module.json and the generated file-header SPDX lines.
%   'Description' (default the template text): the module.json "description".
%   'Version' (default '1.0.0'): the module.json "version".
%   'I18n' (default false): when true, emit the opt-in i18nHelpers register /
%           unregister blocks (guarded by isdir(.../locale)) into etc/startup.m /
%           etc/finish.m and seed empty locale/<name>-errors-en_US.json and
%           locale/<name>-ui-en_US.json stubs, so the module's own "<name>:*"
%           error/warning templates and _()/_W() strings can be localized (fill
%           the catalogs with ngen.i18n). When false the output is byte-identical.
%   Returns the created path DESTINATION/NAME (or, with DryRun, the planned
%   paths cellstr) as an optional output.
function varargout = module(NGEN_NAME, NGEN_DESTINATION, opts)
  arguments
    NGEN_NAME {ngen_mustBeValidName}
    NGEN_DESTINATION {ngen_mustBeExistingDirectory}
    opts.Kind {ngen_mustBeKind} = 'macro'
    opts.Force (1,1) {mustBeNumericOrLogical} = false
    opts.DryRun (1,1) {mustBeNumericOrLogical} = false
    opts.TemplateDir {ngen_mustBeOptionalTemplateDir} = ''
    opts.Author {ngen_mustBeMetaText} = ''
    opts.License {ngen_mustBeSpdxLicense} = ''
    opts.Description {ngen_mustBeMetaText} = ''
    opts.Version {ngen_mustBeVersion} = ''
    opts.I18n (1,1) {mustBeNumericOrLogical} = false
  end
  switch lower(char(opts.Kind))
    case 'macro'
      template = 'macro';
    case 'builtin'
      template = 'builtin';
  end
  meta = ngen_meta_from_opts(opts);
  result = ngen_scaffold(NGEN_NAME, NGEN_DESTINATION, template, opts.Force, opts.DryRun, opts.TemplateDir, meta);
  target = ngen_fwd_slash([char(NGEN_DESTINATION), '/', char(NGEN_NAME)]);
  if logical(opts.DryRun)
    % Complete the plan with the standard hygiene files this verb also emits.
    result = [result(:); ngen_hygiene_planned(target, meta)'];
  else
    % Emit LICENSE / CHANGELOG.md / .gitignore / .editorconfig / .nmignore /
    % nelson-format.json / CI workflow so the scaffolded module is immediately
    % publishable.
    ngen_scaffold_hygiene(target, meta, template);
    if nargout == 0
      hint = ngen_load_hint(target, char(NGEN_NAME));
      for k = 1:numel(hint)
        disp(hint{k});
      end
    end
  end
  if nargout > 0
    varargout{1} = result;
  end
end
%=============================================================================
