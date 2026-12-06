%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% tf = ngen_wrap_header_has_cpp(HEADERPATH)
%   Lightweight, toolchain-free heuristic: does the '.h' header at HEADERPATH
%   declare C++ constructs (a class, an access specifier, a namespace, a template
%   or a reference parameter) that mean ngen.wrap should route to ngen.cppclass
%   rather than to the plain-C ngen.extension?
%
%   This is a heuristic, not a C++ parser (ngen.cppclass runs clang for the real
%   parse). A missing or unreadable file is treated as NOT C++ (fall back to the
%   C route, which then validates existence). Comment and string noise is not
%   stripped: the markers below are specific enough that a plain-C header does not
%   trip them, and 'Language','cpp' remains the explicit override.
function tf = ngen_wrap_header_has_cpp(HEADERPATH)
  tf = false;
  headerPath = char(HEADERPATH);
  if ~isfile(headerPath)
    return
  end
  txt = fileread(headerPath);
  if isempty(txt)
    return
  end
  % Access specifiers and namespaces are unambiguous C++ markers.
  markers = { ...
    '\<class\s+[A-Za-z_]\w*', ...      % class Foo
    '\<namespace\s+[A-Za-z_]\w*', ...  % namespace ns
    '\<namespace\s*\{', ...            % anonymous namespace
    '\<template\s*<', ...              % template <
    '\<public\s*:', ...
    '\<private\s*:', ...
    '\<protected\s*:', ...
    '\<virtual\s+', ...
    '\<operator\s*[-+*/=<>!\[\(]', ... % operator overloading
    '::' };                            % scope resolution
  for k = 1:numel(markers)
    if ~isempty(regexp(txt, markers{k}, 'once'))
      tf = true;
      return
    end
  end
end
%=============================================================================
