%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Parse a documented C header with ngen.fromheader into a FUNCTIONS descriptor.
%
% ngen.fromheader parses C function prototypes with a lightweight pure-.m parser
% (no toolchain) and maps each onto the ngen descriptor vocabulary. A C header
% does not encode input/output intent or array sizes, so the result is normally
% a DRAFT with TODO markers to confirm. But ngen.fromheader is Doxygen-aware:
% when the header documents each prototype with @param[in]/@param[out] and
% @brief/@return, the parser sets MODE confidently (no TODO) and captures the
% descriptions - so a well-documented header yields a CLEAN, help-ready binding.
% This demo parses the documented examples/fixtures/mathutils.h.
%=============================================================================
if ~ismodule('ngen')
  run([fileparts(mfilename('fullpathext')), '/../loader.m']);
end
%=============================================================================
disp('=== ngen demo: draft descriptor from a documented C header ===');

thisdir = fileparts(mfilename('fullpathext'));
header = [thisdir, '/fixtures/mathutils.h'];
disp(['Parsing header: ', header]);

% Parse into a descriptor array + a report struct.
[D, report] = ngen.fromheader(header, 'Module', 'mathutils', 'Namespace', 'Mathutils');

disp(['Prototypes parsed : ', num2str(report.descriptorCount)]);
disp(['Clean (0 TODO)    : ', num2str(report.cleanCount)]);
disp(['Needs review      : ', num2str(report.needsReviewCount)]);
disp(['Non-goal stubs    : ', num2str(report.stubCount)]);

% Walk each descriptor: the mapped variables, their captured descriptions, and
% any TODO markers (none, since the header is fully documented).
for k = 1:numel(D)
  f = D(k);
  disp(' ');
  disp(['function ', f.SYMBOL, ' (calling: ', f.CALLING, ') - ', f.DESCRIPTION]);
  for j = 1:numel(f.VARIABLES)
    v = f.VARIABLES(j);
    disp(['    ', v.NAME, ' : ', v.TYPE, ' [', v.MODE, ']  ', v.DESCRIPTION]);
    if isfield(v, 'TODO') && ~isempty(v.TODO)
      for t = 1:numel(v.TODO)
        disp(['        TODO: ', v.TODO{t}]);
      end
    end
  end
  if isfield(f, 'TODO') && ~isempty(f.TODO)
    for t = 1:numel(f.TODO)
      disp(['    TODO: ', f.TODO{t}]);
    end
  end
end

% Because the @param directions resolved every MODE, both descriptors are CLEAN
% (0 TODO) and ready to feed straight to ngen.gateway. Scaffold a builtin module
% and generate with 'EmitHelp', true: the per-builtin help XML is filled with
% the REAL descriptions captured from the doc-comments.
dest = [tempdir(), createGUID()];
mkdir(dest);
try
  created = ngen.module('mathutils', dest, 'Kind', 'builtin');
  ngen.gateway(D, created, 'EmitHelp', true);
  helpXml = [created, '/help/en_US/xml/mathutils_add.xml'];
  disp(' ');
  disp('--- generated help/en_US/xml/mathutils_add.xml (excerpt) ---');
  disp(fileread(helpXml));
  rmdir(dest, 's');
catch e
  if isdir(dest)
    try, rmdir(dest, 's'); catch, end
  end
  rethrow(e);
end

disp('Both prototypes are CLEAN by-value scalars with real help descriptions,');
disp('so the draft is ready to feed straight to ngen.gateway.');
disp('=== demo done ===');
%=============================================================================
