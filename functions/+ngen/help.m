%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen.help()
% list = ngen.help()
%   List every ngen verb with a one-line description. With no output, a tidy
%   aligned list is printed. With an output, a struct array is returned with the
%   fields 'name' (e.g. 'ngen.module') and 'summary' (the one-line description).
%
%   Each one-line description is sourced from the verb's help page
%   (the <short_description> of help/en_US/xml/ngen_<verb>.xml), so this list
%   stays in sync with the documentation automatically.
function varargout = help()
  root = ngen_module_root();
  verbsDir = [root, '/functions/+ngen'];
  helpDir = [root, '/help/en_US/xml'];

  entries = dir([verbsDir, '/*.m']);
  names = {};
  for k = 1:numel(entries)
    if entries(k).isdir
      continue
    end
    [~, base] = fileparts(entries(k).name);
    names{end + 1} = base;
  end
  names = sort(names);

  list = struct('name', {}, 'summary', {});
  for k = 1:numel(names)
    verb = names{k};
    summary = ngen_help_short_description([helpDir, '/ngen_', verb, '.xml']);
    list(end + 1) = struct('name', ['ngen.', verb], 'summary', summary);
  end

  if nargout > 0
    varargout{1} = list;
    return
  end
  ngen_help_print(list);
end
%=============================================================================
function summary = ngen_help_short_description(xmlPath)
  summary = '';
  if ~isfile(xmlPath)
    return
  end
  content = fileread(xmlPath);
  tok = regexp(content, '<short_description>\s*(.*?)\s*</short_description>', 'tokens', 'once');
  if isempty(tok)
    return
  end
  summary = strtrim(tok{1});
  % Unescape the handful of XML entities that appear in these one-liners.
  summary = strrep(summary, '&lt;', '<');
  summary = strrep(summary, '&gt;', '>');
  summary = strrep(summary, '&amp;', '&');
  summary = strrep(summary, '&apos;', char(39));
  summary = strrep(summary, '&quot;', char(34));
end
%=============================================================================
function ngen_help_print(list)
  width = 0;
  for k = 1:numel(list)
    width = max(width, length(list(k).name));
  end
  fprintf('%s\n', 'ngen verbs:');
  for k = 1:numel(list)
    name = list(k).name;
    pad = repmat(' ', 1, width - length(name));
    summary = list(k).summary;
    if isempty(summary)
      summary = '-';
    end
    fprintf('  %s%s  %s\n', name, pad, summary);
  end
end
%=============================================================================
