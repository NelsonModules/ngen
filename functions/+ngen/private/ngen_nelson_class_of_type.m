%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% cls = ngen_nelson_class_of_type(NGENTYPE)
%   Map an ngen scalar/array/character TYPE token onto the Nelson class() name a
%   value of that type carries, so the generated classdef can resolve an
%   overloaded method or constructor by the class of its supplied arguments.
%   The '_array' suffix is dropped (a vector shares its element class); a complex
%   type resolves to its real base class; 'character' maps to 'char'. Returns ''
%   for a type with no single Nelson class (e.g. 'opaque'), which the caller
%   treats as "do not class-dispatch on this argument".
function cls = ngen_nelson_class_of_type(NGENTYPE)
  t = char(NGENTYPE);
  if numel(t) > 6 && strcmp(t(end - 5:end), '_array')
    t = t(1:end - 6);
  end
  switch t
    case 'character'
      cls = 'char';
    case {'double', 'dcomplex'}
      cls = 'double';
    case {'single', 'scomplex'}
      cls = 'single';
    case {'logical', 'int8', 'int16', 'int32', 'int64', ...
        'uint8', 'uint16', 'uint32', 'uint64'}
      cls = t;
    otherwise
      cls = '';
  end
end
%=============================================================================
