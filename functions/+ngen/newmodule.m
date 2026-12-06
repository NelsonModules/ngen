%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% result = ngen.newmodule()
% result = ngen.newmodule('Gui', false, 'Destination', D, 'Name', N, ...)
%
%   Create a complete Nelson module. With 'Gui' true (default) it opens a
%   graphical wizard (a uifigure form) that collects the manifest fields,
%   previews the module.json, and on confirmation scaffolds the module. With
%   'Gui' false it scaffolds directly from the options, without any dialog
%   (scriptable, and usable where no display is available).
%
%   Options (all optional; the wizard asks for what is missing):
%     'Destination' parent directory that will contain the new module.
%     'Name'        module name (a valid identifier).
%     'Title', 'Summary', 'Version' (default 1.0.0), 'Nelson' (default
%     '>=2.0.0'), 'License' (an SPDX id, default MIT), 'Kind' ('macro' or
%     'builtin'), 'Platforms' (cellstr or comma list), 'Keywords' (cellstr or
%     comma list), 'Dependencies' (a struct name->constraint or a comma list),
%     'Author', 'Force' (overwrite an existing module directory), 'I18n'
%     (default false; when true the module is scaffolded with the opt-in
%     i18nHelpers register/unregister blocks and empty locale stubs, ready for
%     ngen.i18n - see ngen.module).
%
%   Returns a struct with fields 'created', 'path', 'manifest' and 'warnings'.
function varargout = newmodule(opts)
  arguments
    opts.Destination {ngen_mustBeMetaText} = ''
    opts.Name {ngen_mustBeMetaText} = ''
    opts.Title {ngen_mustBeMetaText} = ''
    opts.Summary {ngen_mustBeMetaText} = ''
    opts.Version {ngen_mustBeMetaText} = ''
    opts.Nelson {ngen_mustBeMetaText} = ''
    opts.License {ngen_mustBeMetaText} = ''
    opts.Kind {ngen_mustBeMetaText} = 'macro'
    opts.Platforms = {}
    opts.Keywords = {}
    opts.Dependencies = struct()
    opts.Author {ngen_mustBeMetaText} = ''
    opts.Force (1,1) {mustBeNumericOrLogical} = false
    opts.I18n (1,1) {mustBeNumericOrLogical} = false
    opts.Gui (1,1) {mustBeNumericOrLogical} = true
  end
  raw = struct();
  raw.destination = char(opts.Destination);
  raw.name = char(opts.Name);
  raw.title = char(opts.Title);
  raw.summary = char(opts.Summary);
  raw.version = char(opts.Version);
  raw.nelson = char(opts.Nelson);
  raw.license = char(opts.License);
  raw.kind = char(opts.Kind);
  raw.platforms = opts.Platforms;
  raw.keywords = opts.Keywords;
  raw.dependencies = opts.Dependencies;
  raw.author = char(opts.Author);
  raw.force = logical(opts.Force);
  raw.i18n = logical(opts.I18n);
  if ~opts.Gui
    result = ngen_scaffold_from_options(raw);
    if nargout == 0 && isstruct(result) && isfield(result, 'created') && result.created
      hint = ngen_load_hint(result.path, raw.name);
      for k = 1:numel(hint)
        disp(hint{k});
      end
    end
    if nargout > 0
      varargout{1} = result;
    end
    return
  end
  if exist('uifigure') == 0
    error('ngen:noDisplay', 'ngen.newmodule needs a graphical display; pass ''Gui'', false together with the options to scaffold the module without the wizard.');
  end
  result = ngen_newmodule_dialog(raw);
  if nargout > 0
    varargout{1} = result;
  end
end
%=============================================================================
