%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Parse a C header with ngen.fromheader optional Python backend (full fidelity).
%
% The default 'm' parser is a lightweight pure-Nelson regular-expression front
% end. The optional 'python' backend parses the header with the pycparser C
% parser instead, so it resolves what a regex parser cannot: a const POINTER to
% mutable data (double * const x -> in_out) versus a pointer to CONST data
% (const double * x -> input), typedef-resolved bases, precisely classified
% function pointers, and captured struct / enum declarations. ngen stays pure-.m:
% it only orchestrates Python through python_engine and reads back JSON.
%
% This demo uses 'Backend', 'auto', so it runs with or without Python: it uses
% the python backend when the preflight passes (Python >= 3.10 + pycparser, which
% it will pip-install on demand) and otherwise falls back to the .m parser.
% report.backend tells you which parser actually ran.
%=============================================================================
if ~ismodule('ngen')
  run([fileparts(mfilename('fullpathext')), '/../loader.m']);
end
%=============================================================================
disp('=== ngen demo: full-fidelity parsing with the optional Python backend ===');

hdr = [tempdir(), 'ngen_pybackend_', createGUID(), '.h'];
lines = { ...
  'typedef double real_t;', ...
  'typedef real_t real_alias;', ...            % a typedef chain: real_alias -> real_t -> double
  'typedef struct Vec3 { double x; double y; double z; } Vec3;', ...
  '/**', ...
  ' * @brief Scale a buffer in place by a factor.', ...
  ' * @param[in,out] x the buffer, overwritten with the scaled values', ...
  ' * @param[in] n the element count', ...
  ' * @param[in] factor the scale factor', ...
  ' */', ...
  'void geo_scale(real_alias * x, int n, real_alias factor);', ...
  'void geo_touch(double * const p, int n);', ...   % const pointer, MUTABLE data
  'Vec3* geo_make(double x, double y, double z);' };  % struct-returning-by-pointer
filewrite(hdr, lines);

try
  % 'auto': use pycparser when available, else fall back to the .m parser.
  [D, report] = ngen.fromheader(hdr, 'Module', 'geo', 'Namespace', 'Geo', 'Backend', 'auto');

  disp(['Backend used      : ', report.backend]);
  disp(['Prototypes parsed : ', num2str(report.descriptorCount)]);
  disp(['Non-goal stubs    : ', num2str(report.stubCount)]);
  if isfield(report, 'structs')
    disp(['Struct decls kept : ', num2str(numel(report.structs))]);
  end

  % Show each resolved descriptor: its mapped variables, MODE and descriptions.
  for k = 1:numel(D)
    f = D(k);
    disp(' ');
    disp(['function ', f.SYMBOL, ' (calling: ', f.CALLING, ')']);
    for j = 1:numel(f.VARIABLES)
      v = f.VARIABLES(j);
      disp(['    ', v.NAME, ' : ', v.TYPE, ' [', v.MODE, ']  ', v.DESCRIPTION]);
    end
  end

  % Highlight the fidelity difference on geo_touch's 'p' (double * const p): the
  % python backend classifies it as in_out (a const pointer to mutable data),
  % whereas the .m regex parser sees the bare 'const' token and says input.
  disp(' ');
  for k = 1:numel(D)
    if strcmp(D(k).NELSON_NAME, 'geo_touch')
      disp(['geo_touch p MODE (', report.backend, ' backend): ', D(k).VARIABLES(1).MODE]);
    end
  end
  if strcmp(report.backend, 'python')
    disp('  -> ''in_out'' is correct: a const pointer to MUTABLE data.');
  else
    disp('  -> the .m parser reports ''input''; enable the python backend for the exact classification.');
  end

  delete(hdr);
catch e
  if isfile(hdr)
    try, delete(hdr); catch, end
  end
  rethrow(e);
end

disp('=== demo done ===');
%=============================================================================
