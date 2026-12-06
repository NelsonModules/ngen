%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen verbs are package-member macros (functions/+ngen/<verb>.m). Once the
% functions directory is on the path, Nelson's text_completion module indexes
% them under their fully-qualified dotted name (ngen.config, ngen.diff, ...) and
% the 'completion' builtin lists them for the 'ngen.' prefix at the prompt - with
% no registration API and no ngen-side code. This test proves the new verbs
% complete through that supported, dynamic mechanism.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
% The completion query builtin lives in the text_completion module; skip cleanly
% if it is not available in this build.
if exist('completion') == 0
  return
end
rehash();
%=============================================================================
% The completer strips the 'ngen.' container and returns the leaf names.
s = completion('ngen.co');
assert_istrue(isstruct(s));
assert_istrue(isfield(s, 'macros'));
assert_istrue(local_has(s.macros, 'config'));
%=============================================================================
s = completion('ngen.dif');
assert_istrue(local_has(s.macros, 'diff'));
%=============================================================================
s = completion('ngen.stat');
assert_istrue(local_has(s.macros, 'status'));
%=============================================================================
% A couple of pre-existing verbs complete the same way (guards a regression in
% the package-member indexing this feature relies on).
s = completion('ngen.inf');
assert_istrue(local_has(s.macros, 'info'));
%=============================================================================
function tf = local_has(list, name)
  tf = false;
  if isempty(list)
    return
  end
  for k = 1:numel(list)
    if strcmp(char(list{k}), name)
      tf = true;
      return
    end
  end
end
%=============================================================================
