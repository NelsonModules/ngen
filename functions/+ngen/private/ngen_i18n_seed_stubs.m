%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% files = ngen_i18n_seed_stubs(TARGET, NAME)
% files = ngen_i18n_seed_stubs(TARGET, NAME, DRYRUN)
%   Seed the empty en_US locale catalogs of a freshly scaffolded module so its
%   opt-in i18nHelpers('register', ...) guard (isdir(TARGET/locale)) is satisfied
%   from the first load and the catalogs are ready for ngen.i18n to refresh:
%     TARGET/locale/NAME-errors-en_US.json   ({} until sources are extracted)
%     TARGET/locale/NAME-ui-en_US.json        ({} until _()/_W() strings appear)
%   The empty catalog form is '{}\n', matching what ngen.i18n itself writes.
%   Existing files are left untouched. When DRYRUN is true nothing is written and
%   the returned cellstr is the plan (the created locale directory followed by
%   the two catalog files); otherwise the two catalog files are returned.
function files = ngen_i18n_seed_stubs(target, name, dryRun)
  if nargin < 3 || isempty(dryRun)
    dryRun = false;
  end
  target = char(target);
  name = char(name);
  localeDir = [target, '/locale'];
  errFile = [localeDir, '/', name, '-errors-en_US.json'];
  uiFile = [localeDir, '/', name, '-ui-en_US.json'];
  if logical(dryRun)
    files = {ngen_fwd_slash(localeDir), ngen_fwd_slash(errFile), ngen_fwd_slash(uiFile)};
    return
  end
  if ~isdir(localeDir)
    mkdir(localeDir);
  end
  if ~isfile(errFile)
    filewrite(errFile, sprintf('{}\n'));
  end
  if ~isfile(uiFile)
    filewrite(uiFile, sprintf('{}\n'));
  end
  files = {ngen_fwd_slash(errFile), ngen_fwd_slash(uiFile)};
end
%=============================================================================
