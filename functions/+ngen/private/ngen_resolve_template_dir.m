%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% [dir, source] = ngen_resolve_template_dir(TEMPLATEID, USERTEMPLATEDIR)
%   Resolve the directory holding the template TEMPLATEID (e.g. 'macro',
%   'builtin', 'nflow', 'coremodule/builtin'). When USERTEMPLATEDIR is non-empty
%   and contains a matching TEMPLATEID subtree, that user template is used and
%   SOURCE is 'user'; otherwise the embedded <ngen>/templates/TEMPLATEID is used
%   and SOURCE is 'embedded'. This keeps the default (no user dir) behavior
%   identical while letting a caller override a single template kind.
function [dir, source] = ngen_resolve_template_dir(templateId, userTemplateDir)
  if nargin >= 2 && ~isempty(userTemplateDir)
    candidate = [ngen_fwd_slash(char(userTemplateDir)), '/', templateId];
    if isdir(candidate)
      dir = candidate;
      source = 'user';
      return
    end
  end
  dir = [ngen_module_root(), '/templates/', templateId];
  source = 'embedded';
end
%=============================================================================
