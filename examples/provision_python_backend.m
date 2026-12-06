%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Provision ngen's OPTIONAL Python backends explicitly (offline / CI setup).
%
% ngen's Python-backed verbs - ngen.fromheader('Backend', 'python') (the C
% full-fidelity pycparser backend) and ngen.cppclass (the C++ libclang backend) -
% install their Python package lazily on first use. ngen.provision does the same
% up front, so you can prepare the toolchain in a controlled step (offline, CI)
% or simply avoid the first-call delay. Installing ngen with the module manager
% pulls NO Python packages by design; provisioning is what puts them there.
%
% This demo uses ngen.provision('check'), which is SIDE-EFFECT-FREE: it only
% reports what is present and installs nothing, so it is safe to run in any
% environment - with or without a Python configured through pyenv. To actually
% install the missing packages, drop the 'check' (ngen.provision(), and
% ngen.provision('CppSupport', true) to also get the C++ backend).
%=============================================================================
if ~ismodule('ngen')
  run([fileparts(mfilename('fullpathext')), '/../loader.m']);
end
%=============================================================================
disp('=== ngen demo: provision the optional Python backends (diagnose only) ===');

% Diagnose-only: report presence/absence, install nothing.
report = ngen.provision('check');

disp(['Ready (C backend) : ', mat2str(report.ok)]);
disp(['python_engine     : ', mat2str(report.python.available)]);
if report.python.available
  disp(['Python executable : ', report.python.executable]);
  disp(['Python version    : ', report.python.version]);
end
disp(['pycparser (C)     : ', report.pycparser]);
disp(['libclang  (C++)   : ', report.libclang]);

disp(' ');
disp('Trace:');
for k = 1:numel(report.messages)
  disp(['  - ', report.messages{k}]);
end

disp(' ');
if report.ok
  disp('The C full-fidelity backend is ready: ngen.fromheader(..., ''Backend'', ''python'') will use pycparser.');
else
  if report.python.available
    disp('Python is configured but pycparser is missing; run ngen.provision() to install it.');
  else
    disp('No Python is configured; run pyenv(''Version'', ''<path-to-python>'') (>= 3.10), then ngen.provision().');
    disp('The pure-.m backend (ngen.fromheader ''Backend'', ''m'') needs no Python at all.');
  end
end

disp('=== demo done ===');
%=============================================================================
