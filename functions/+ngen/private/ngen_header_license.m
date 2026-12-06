%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Header comment block for a generated source file.
%
%   ngen_header_license()                       legacy Nelson-core header
%   ngen_header_license(moduleName, licenseId)  header attributed to the target
%                                               module, carrying its SPDX id
%
% To keep the generated output byte-identical for Nelson's own internal
% builtins (which are LGPL-3.0-or-later), the legacy "part of Nelson" block is
% returned when no module is given, when no license is given, or when the
% module license is the Nelson-core default (LGPL-3.0-or-later). A module that
% declares a different license (e.g. an external toolbox under GPL-2.0-or-later)
% gets a header attributed to that module, with its own SPDX identifier - so a
% generated file is never mislabelled as part of Nelson under Nelson's license.
function txt = ngen_header_license(moduleName, licenseId)
  if nargin < 1
    moduleName = '';
  end
  if nargin < 2
    licenseId = '';
  end
  useLegacy = isempty(moduleName) || isempty(licenseId) || ...
    strcmp(char(licenseId), 'LGPL-3.0-or-later');
  if useLegacy
    txt = {'//=============================================================================';
    '// This file is part of Nelson.';
    '//=============================================================================';
    '// LICENCE_BLOCK_BEGIN';
    '// SPDX-License-Identifier: LGPL-3.0-or-later';
    '// LICENCE_BLOCK_END';
    '//============================================================================='};
    return;
  end
  txt = {'//=============================================================================';
  ['// This file is part of the ', char(moduleName), ' module for Nelson.'];
  '//=============================================================================';
  '// LICENCE_BLOCK_BEGIN';
  ['// SPDX-License-Identifier: ', char(licenseId)];
  '// LICENCE_BLOCK_END';
  '//============================================================================='};
end
%=============================================================================
