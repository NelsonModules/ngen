%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% meta = ngen_meta_from_opts(OPTS)
%   Extract the prefilled-metadata options (Author / License / Description /
%   Version) and the I18n flag from a scaffolding verb's OPTS struct into the
%   compact META struct the token builder (ngen_metadata_tokens) and the
%   scaffolder consume. A field absent from OPTS or left empty stays empty, i.e.
%   "unset" (the historical default is kept), so an omitted option leaves the
%   generated output byte-identical. I18n defaults to false (no i18n block, no
%   locale stubs), also byte-identical.
function meta = ngen_meta_from_opts(opts)
  meta = ngen_metadata_defaults();
  meta.Author = '';
  meta.License = '';
  meta.Description = '';
  meta.Version = '';
  meta.I18n = false;
  if isfield(opts, 'Author') && ~isempty(opts.Author)
    meta.Author = char(opts.Author);
  end
  if isfield(opts, 'License') && ~isempty(opts.License)
    meta.License = char(opts.License);
  end
  if isfield(opts, 'Description') && ~isempty(opts.Description)
    meta.Description = char(opts.Description);
  end
  if isfield(opts, 'Version') && ~isempty(opts.Version)
    meta.Version = char(opts.Version);
  end
  if isfield(opts, 'I18n') && ~isempty(opts.I18n)
    meta.I18n = logical(opts.I18n);
  end
end
%=============================================================================
