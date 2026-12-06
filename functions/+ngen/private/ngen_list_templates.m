%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% names = ngen_list_templates()
%   Scan <ngen>/templates and return the available template identifiers as a
%   sorted cellstr. A top-level directory that directly contains files is a
%   template (e.g. 'macro', 'builtin', 'nflow'); a top-level directory that
%   contains only subdirectories is a group, and each subdirectory is reported
%   as 'group/leaf' (e.g. 'coremodule/builtin', 'coremodule/macro').
function names = ngen_list_templates(templatesRoot)
  names = {};
  if nargin < 1 || isempty(templatesRoot)
    templatesRoot = [ngen_module_root(), '/templates'];
  end
  templatesRoot = ngen_fwd_slash(char(templatesRoot));
  if ~isdir(templatesRoot)
    return
  end
  top = dir(templatesRoot);
  for k = 1:numel(top)
    nm = top(k).name;
    if strcmp(nm, '.') || strcmp(nm, '..') || ~top(k).isdir
      continue;
    end
    if length(nm) >= 8 && strcmp(nm(1:8), 'gateway_')
      continue; % internal emission partial, not a scaffolding profile
    end
    if strcmp(nm, 'macro_function')
      continue; % single-function skeleton used by ngen.addmacro, not a profile
    end
    tdir = [templatesRoot, '/', nm];
    % A scaffolding profile is a template tree carrying a manifest
    % (module.json.in or library.json.in). Shared asset directories such as
    % licenses/ and common/ hold files but no manifest, so they are not
    % profiles; coremodule holds its profiles one level down.
    if ngen_dir_has_manifest(tdir)
      names{end + 1} = nm;
    else
      sub = dir(tdir);
      for j = 1:numel(sub)
        sn = sub(j).name;
        if strcmp(sn, '.') || strcmp(sn, '..') || ~sub(j).isdir
          continue;
        end
        if ngen_dir_has_manifest([tdir, '/', sn])
          names{end + 1} = [nm, '/', sn];
        end
      end
    end
  end
  names = sort(names);
end
%=============================================================================
function tf = ngen_dir_has_manifest(d)
  tf = isfile([d, '/module.json.in']) || isfile([d, '/library.json.in']);
end
%=============================================================================
