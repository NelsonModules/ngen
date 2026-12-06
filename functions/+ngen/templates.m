%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% names = ngen.templates()
% names = ngen.templates('TemplateDir', USERDIR)
%   List the templates available to the scaffolding verbs. With no option the
%   embedded templates are discovered by scanning <ngen>/templates and returned
%   as a sorted cellstr of identifiers, e.g. {'builtin', 'coremodule/builtin',
%   'coremodule/macro', 'macro', 'nflow'}. Leaf templates map to a profile of
%   ngen.module / ngen.blocklib; 'coremodule/*' templates back ngen.coremodule.
%
%   With 'TemplateDir' set to a user template tree, both the embedded templates
%   AND the user templates discovered under USERDIR are listed, each labeled
%   with its source: '<id> [embedded]' and '<id> [user]'. A user template of a
%   given kind (matching identifier) overrides the embedded one at scaffold
%   time; ngen.module / ngen.blocklib / ngen.coremodule accept the same
%   'TemplateDir' option.
function names = templates(opts)
  arguments
    opts.TemplateDir {ngen_mustBeOptionalTemplateDir} = ''
  end
  embedded = ngen_list_templates();
  userDir = char(opts.TemplateDir);
  if isempty(userDir)
    names = embedded;
    return
  end
  user = ngen_list_templates(userDir);
  names = {};
  for k = 1:numel(embedded)
    names{end + 1} = [embedded{k}, ' [embedded]'];
  end
  for k = 1:numel(user)
    names{end + 1} = [user{k}, ' [user]'];
  end
end
%=============================================================================
