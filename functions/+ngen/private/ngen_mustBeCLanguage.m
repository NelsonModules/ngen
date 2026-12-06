%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen_mustBeCLanguage(LANGUAGE)
%   Validator (usable inside an arguments block) for ngen.fromheader 'Language'.
%   The pure-.m prototype parser understands C declarations only, so only 'c'
%   (case-insensitive) is accepted for now. Raises ngen:unsupportedLanguage
%   (C++/Rust symbol support is a later roadmap item).
function ngen_mustBeCLanguage(LANGUAGE)
  if ~(ischar(LANGUAGE) || isStringScalar(LANGUAGE))
    error('ngen:unsupportedLanguageLanguageC', 'Language must be ''c''.');
  end
  if ~strcmpi(char(LANGUAGE), 'c')
    error('ngen:unsupportedLanguageOnlyCLanguageSupported', 'only the ''c'' Language is supported by the header parser.');
  end
end
%=============================================================================
