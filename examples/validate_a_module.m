%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Validate a generated module structure and sources with ngen.doctor + ngen.lint.
%
% ngen.doctor checks a module's STRUCTURE and manifest (module.json fields,
% loader.m / etc / functions present and consistent, and - for a builtin module -
% builtin/ and Gateway.cpp). ngen.lint runs CONVENTION checks over the sources
% (no non-ASCII bytes, no leftover @NGEN_*@ template token, no proprietary tool
% name, primary function name matches file name, SPDX header present). Both return
% a report struct with .ok, .errors and .warnings. This demo scaffolds a fresh
% module and prints both reports.
%=============================================================================
if ~ismodule('ngen')
  run([fileparts(mfilename('fullpathext')), '/../loader.m']);
end
%=============================================================================
disp('=== ngen demo: doctor and lint reports ===');

NAME = 'checkme';
parent = [tempdir(), createGUID()];
mkdir(parent);
try
  created = ngen.module(NAME, parent, 'Kind', 'macro');
  disp(['Validating module at: ', created]);

  % Structure / manifest report.
  d = ngen.doctor(created);
  ngen_demo_report('ngen.doctor', d);

  % Source-convention report.
  l = ngen.lint(created);
  ngen_demo_report('ngen.lint', l);

  rmdir(parent, 's');
catch e
  if isdir(parent)
    try, rmdir(parent, 's'); catch, end
  end
  rethrow(e);
end
disp('=== demo done ===');
%=============================================================================
function ngen_demo_report(name, r)
  disp(['--- ', name, ' ---']);
  disp(['  ok       : ', mat2str(r.ok)]);
  disp(['  errors   : ', num2str(numel(r.errors))]);
  for k = 1:numel(r.errors)
    disp(['      - ', r.errors{k}]);
  end
  disp(['  warnings : ', num2str(numel(r.warnings))]);
  for k = 1:numel(r.warnings)
    disp(['      - ', r.warnings{k}]);
  end
end
%=============================================================================
