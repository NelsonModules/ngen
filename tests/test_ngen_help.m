%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
% (1) Returned form: a non-empty struct array with name/summary fields.
d = ngen.help();
assert_istrue(isstruct(d));
assert_istrue(numel(d) > 5);
assert_istrue(isfield(d, 'name'));
assert_istrue(isfield(d, 'summary'));
%=============================================================================
% (2) Known verbs appear, each with its one-line description.
allNames = {d.name};
for want = {'ngen.module', 'ngen.doctor', 'ngen.version', 'ngen.help', 'ngen.info'}
  assert_istrue(any(strcmp(allNames, want{1})), ['missing verb: ', want{1}]);
end
% Every entry names an ngen verb.
for k = 1:numel(d)
  assert_istrue(strncmp(d(k).name, 'ngen.', 5));
end
% At least the core verbs carry a non-empty summary.
for k = 1:numel(d)
  if strcmp(d(k).name, 'ngen.module')
    assert_istrue(~isempty(d(k).summary));
  end
end
%=============================================================================
% (3) No-output form prints and does not error.
txt = evalc('ngen.help();');
assert_istrue(contains(txt, 'ngen.module'));
assert_istrue(contains(txt, 'ngen verbs:'));
%=============================================================================
