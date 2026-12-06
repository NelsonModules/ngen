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
names = ngen.templates();
assert_istrue(iscell(names));
% The five embedded templates must be listed, sorted.
expected = {'builtin', 'coremodule/builtin', 'coremodule/macro', 'macro', 'nflow'};
assert_isequal(names(:)', expected);
% Idempotent / stable.
names2 = ngen.templates();
assert_isequal(names, names2);
%=============================================================================
