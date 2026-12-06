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
destParent = strrep([tempdir(), 'test_ngen_', createGUID()], '\', '/');
try
  mkdir(destParent);

  % (1) A freshly generated macro module is clean.
  m = strrep(ngen.module('cleanmod', destParent), '\', '/');
  r = ngen.lint(m);
  assert_istrue(isstruct(r));
  assert_istrue(r.ok);
  assert_istrue(isempty(r.errors));

  % (2) Inject convention violations into a scratch tree and lint them.
  bad = [destParent, '/bad'];
  mkdir([bad, '/functions']);

  % Leftover, unsubstituted template token.
  filewrite([bad, '/functions/leftover.m'], { ...
    '% SPDX-License-Identifier: LGPL-3.0-or-later', ...
    'function leftover()', '  x = ''@NGEN_NAME@'';', 'end' });

  % Non-ASCII byte (built from a code point so this test file stays ASCII).
  filewrite([bad, '/functions/nonascii.m'], { ...
    '% SPDX-License-Identifier: LGPL-3.0-or-later', ...
    ['function nonascii()  % ', char(233)], '  y = 1;', 'end' });

  % Reference to a proprietary tool name (assembled to keep this source ASCII
  % and free of the literal name).
  proprietary = char([77 65 84 76 65 66]);
  filewrite([bad, '/functions/proprietary.m'], { ...
    '% SPDX-License-Identifier: LGPL-3.0-or-later', ...
    'function proprietary()', ['  % see ', proprietary, ' for details'], 'end' });

  % Primary function name that does not match the file name.
  filewrite([bad, '/functions/wrongname.m'], { ...
    '% SPDX-License-Identifier: LGPL-3.0-or-later', ...
    'function other_name()', '  z = 2;', 'end' });

  % Missing SPDX license header (warning only).
  filewrite([bad, '/functions/nolicense.m'], { ...
    'function nolicense()', '  w = 3;', 'end' });

  rb = ngen.lint(bad);
  assert_isfalse(rb.ok);
  assert_istrue(any(contains(rb.errors, 'unsubstituted template token')));
  assert_istrue(any(contains(rb.errors, 'non-ASCII')));
  assert_istrue(any(contains(rb.errors, 'proprietary tool name')));
  assert_istrue(any(contains(rb.errors, 'does not match')));
  assert_istrue(any(contains(rb.warnings, 'no SPDX license header')));

  rmdir(destParent, 's');
catch ex
  if isdir(destParent)
    rmdir(destParent, 's');
  end
  rethrow(ex);
end
%=============================================================================
