%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen.provision: an explicit, offline/CI-friendly helper to check and (on demand)
% install ngen's OPTIONAL Python dependencies (pycparser for the C backend,
% libclang for C++). This test asserts the report shape and that 'check' is
% side-effect-free; it NEVER uninstalls a package and does not depend on Python
% being present (the "no python" branch is asserted from the report itself).
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
% (1) ngen.provision('check') returns a report with the documented fields and
%     installs nothing.
r = ngen.provision('check');
assert_istrue(isstruct(r));
for f = {'ok', 'action', 'python', 'pycparser', 'libclang', 'messages'}
  assert_istrue(isfield(r, f{1}));
end
assert_istrue(isfield(r.python, 'available'));
assert_istrue(isfield(r.python, 'executable'));
assert_istrue(isfield(r.python, 'version'));
assert_isequal(r.action, 'check');
assert_istrue(iscell(r.messages));
assert_istrue(islogical(r.ok));
% The state strings are drawn from the documented vocabularies.
assert_istrue(any(strcmp(r.pycparser, {'present', 'installed', 'failed', 'missing'})));
assert_istrue(any(strcmp(r.libclang, {'present', 'installed', 'failed', 'skipped', 'missing'})));
% 'check' is diagnose-only: it never runs an install.
assert_isfalse(any(contains(r.messages, 'installing')));
%=============================================================================
% (2) Present machine vs. no-Python machine: either way, a clean report (never an
%     error for a missing OPTIONAL package or an unconfigured environment).
if r.python.available
  % This dev/CI machine has pycparser installed, so 'check' reports it present
  % without installing anything.
  assert_isequal(r.pycparser, 'present');
  % A default ensure() is then a no-op: pycparser stays present, nothing installed.
  r2 = ngen.provision();
  assert_isequal(r2.action, 'ensure');
  assert_isequal(r2.pycparser, 'present');
  assert_istrue(r2.ok);
  assert_isfalse(any(contains(r2.messages, 'installing')));
  % Without CppSupport, libclang is not provisioned by 'ensure'.
  assert_isequal(r2.libclang, 'skipped');
  % 'check' always reports libclang presence (present or missing, not skipped).
  assert_istrue(any(strcmp(r.libclang, {'present', 'missing'})));
  % AutoInstall false is diagnose-only too: it installs nothing.
  r4 = ngen.provision('AutoInstall', false);
  assert_isequal(r4.action, 'ensure');
  assert_isfalse(any(contains(r4.messages, 'installing')));
else
  % No Python configured: a clean report with guidance, not a thrown error.
  assert_isfalse(r.ok);
  assert_isequal(r.pycparser, 'missing');
  assert_isequal(r.libclang, 'missing');
  assert_isfalse(isempty(r.messages));
end
%=============================================================================
% (3) Name-value parsing: 'CppSupport' is an option, not an action (the default
%     action stands), and libclang is then part of the report.
rc = ngen.provision('check', 'CppSupport', true);
assert_isequal(rc.action, 'check');
assert_istrue(any(strcmp(rc.libclang, {'present', 'installed', 'failed', 'missing'})));
% First arg being the option name (no action) also keeps the default action.
ro = ngen.provision('CppSupport', true);
assert_isequal(ro.action, 'ensure');
%=============================================================================
% (4) An unknown action is invalid usage -> a ngen:* error.
unknownRejected = false;
try
  ngen.provision('bogus');
catch ex
  unknownRejected = startsWith(ex.identifier, 'ngen:invalidAction');
end
assert_istrue(unknownRejected);
%=============================================================================
