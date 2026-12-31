%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% [names, values] = ngen_metadata_tokens(META, TEMPLATE)
%   Build the render tokens that carry the prefilled metadata options into a
%   scaffolded manifest and file headers:
%     @NGEN_VERSION@       the manifest "version"     (default '1.0.0')
%     @NGEN_LICENSE@       the SPDX license id        (default 'LGPL-3.0-or-later')
%     @NGEN_DESCRIPTION@   the manifest description   (default: the template's
%                          historical text via ngen_default_description)
%     @NGEN_AUTHOR_FIELD@  a conditional manifest author line: '' when no Author
%                          is given (so the output is byte-identical to today),
%                          or '\n  "authors": ["NAME"],' when one is
%                          ("author": "NAME" for the nflow library.json).
%   META is a struct with optional fields Author / License / Description /
%   Version; an empty or absent field falls back to the default above. TEMPLATE
%   is the scaffolding template id (e.g. 'macro', 'builtin', 'nflow').
function [names, values] = ngen_metadata_tokens(META, TEMPLATE)
  d = ngen_metadata_defaults();
  % Prefill Author / License from the persistent ngen configuration when the
  % user has set one. When unset, ngen_config_default returns the historical
  % fallback unchanged, so the generated output stays byte-identical.
  author = ngen_config_default('Author', d.Author);
  license = ngen_config_default('License', d.License);
  description = ngen_default_description(TEMPLATE);
  version = d.Version;
  if isfield(META, 'Author') && ~isempty(META.Author)
    author = char(META.Author);
  end
  if isfield(META, 'License') && ~isempty(META.License)
    license = char(META.License);
  end
  if isfield(META, 'Description') && ~isempty(META.Description)
    description = char(META.Description);
  end
  if isfield(META, 'Version') && ~isempty(META.Version)
    version = char(META.Version);
  end
  if isempty(author)
    authorField = '';
  elseif strcmp(TEMPLATE, 'nflow')
    % library.json is not an nmm manifest: it keeps a single "author"
    authorField = [char(10), '  "author": "', author, '",'];
  else
    % module.json: nmm expects an "authors" array
    authorField = [char(10), '  "authors": ["', author, '"],'];
  end
  names = {'@NGEN_VERSION@', '@NGEN_LICENSE@', '@NGEN_DESCRIPTION@', '@NGEN_AUTHOR_FIELD@'};
  values = {version, license, description, authorField};
end
%=============================================================================
