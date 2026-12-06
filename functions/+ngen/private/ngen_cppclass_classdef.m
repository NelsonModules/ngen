%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% txt = ngen_cppclass_classdef(CLASSDESC, LICENSE)
%   Generate the idiomatic Nelson 'classdef <Class> < handle' wrapper for a bound
%   C++ class (CLASSDESC from ngen_cppclass_descriptors). The wrapper stores the
%   native object as an opaque uint64 handle and forwards each call to the
%   generated extern "C" shim builtins:
%     obj = Class(args)     -> handle = Class_new[_n](args)
%     y = obj.method(x)     -> Class_method[_n](obj.handle, x)
%     delete(obj) / clear   -> Class_delete(obj.handle)
%   Overloaded constructors / methods dispatch by argument count (numeric-suffix
%   disambiguation); true type-based overload resolution is out of scope.
%
%   This is a thin adapter over the shared code generator ngen_classdef_emit; the
%   same generator produces the RAII wrapper for a flat C handle API
%   (ngen.extension 'ObjectApi'). Called with the default OPTS it emits the
%   historical ngen.cppclass wrapper byte-for-byte.
function txt = ngen_cppclass_classdef(CLASSDESC, LICENSE)
  if nargin < 2 || isempty(LICENSE)
    LICENSE = 'LGPL-3.0-or-later';
  end
  txt = ngen_classdef_emit(CLASSDESC, LICENSE, struct());
end
%=============================================================================
