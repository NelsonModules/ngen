%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% paths = ngen_hygiene_planned(TARGET, META)
%   The absolute paths (under TARGET) of the hygiene files ngen_scaffold_hygiene
%   WOULD create, so a DryRun plan can list them without writing anything. Kept
%   in sync with ngen_scaffold_hygiene.
function paths = ngen_hygiene_planned(target, meta)
  target = ngen_fwd_slash(char(target));
  d = ngen_metadata_defaults();
  licenseId = d.License;
  if isfield(meta, 'License') && ~isempty(meta.License)
    licenseId = char(meta.License);
  end
  paths = {[target, '/LICENSE'], ...
    [target, '/CHANGELOG.md'], ...
    [target, '/.gitignore'], ...
    [target, '/.editorconfig'], ...
    [target, '/.nmignore'], ...
    [target, '/nelson-format.json'], ...
    [target, '/.github'], ...
    [target, '/.github/workflows'], ...
    [target, '/.github/workflows/tests.yml']};
  if isfile([ngen_module_root(), '/templates/licenses/', licenseId, '.NOTICE.txt'])
    paths{end + 1} = [target, '/NOTICE'];
  end
end
%=============================================================================
