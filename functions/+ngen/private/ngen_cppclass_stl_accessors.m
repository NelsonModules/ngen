%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% [gateways, shimLines, kinds] = ngen_cppclass_stl_accessors(SHIMSPECS, MODULE, NAMESPACE)
%   An STL container return (std::string / std::vector<T>) is carried across the
%   boundary as an opaque handle to a heap copy, then read back on the Nelson
%   side through a small, UNIFORM set of accessor builtins - one family per
%   distinct returned element kind, generated ONCE for the whole module:
%     ngen_stl_string_size / _get / _free                (a std::string handle)
%     ngen_stl_vec_<elem>_size / _get / _free            (a std::vector handle)
%   'size' returns the element count, 'get' fills a preallocated Nelson vector of
%   that many elements, 'free' deletes the heap copy. Returns:
%     gateways   the FUNCTIONS struct array to hand ngen.gateway (opaque/int64/
%                array marshalling only - the ordinary ngen vocabulary).
%     shimLines  the extern "C" C++ bodies of those accessors (a cellstr).
%     kinds      the distinct accessor descriptors (for the caller's report).
function [gateways, shimLines, kinds] = ngen_cppclass_stl_accessors(SHIMSPECS, MODULE, NAMESPACE)
  moduleName = char(MODULE);
  namespace = char(NAMESPACE);
  kinds = ngen_collect_stl_return_kinds(SHIMSPECS);
  gateways = ngen_empty_gateway_array_stl();
  shimLines = {};
  for k = 1:numel(kinds)
    d = kinds{k};
    g = ngen_stl_accessor_gateways(d, moduleName, namespace);
    for j = 1:numel(g)
      gateways(end + 1) = g(j);
    end
    shimLines = [shimLines; ngen_stl_accessor_shim(d)];
  end
end
%=============================================================================
% The distinct STL return kinds used across every shim spec, as descriptors:
%   .kind      'string' | 'vector'
%   .prefix    the accessor symbol prefix ('ngen_stl_string' /
%              'ngen_stl_vec_<elem_ngen>')
%   .ngen      the Nelson element TYPE ('int8' for a string's bytes, else the
%              vector element)
%   .cpp       the C++ element type used in the shim buffer copy ('char' for a
%              string; the canonical fixed-width type for a vector element)
%   .container the C++ heap type the handle points at ('std::string' /
%              'std::vector<cpp>')
function kinds = ngen_collect_stl_return_kinds(SHIMSPECS)
  kinds = {};
  seen = {};
  for k = 1:numel(SHIMSPECS)
    if ~isfield(SHIMSPECS(k), 'ret_stl')
      continue
    end
    rs = SHIMSPECS(k).ret_stl;
    if isempty(rs) || ~isfield(rs, 'kind') || isempty(char(rs.kind))
      continue
    end
    d = ngen_stl_kind_descriptor(rs);
    if any(strcmp(seen, d.prefix))
      continue
    end
    seen{end + 1} = d.prefix;
    kinds{end + 1} = d;
  end
end
%=============================================================================
function d = ngen_stl_kind_descriptor(rs)
  if strcmp(rs.kind, 'string')
    d = struct('kind', 'string', 'prefix', 'ngen_stl_string', 'ngen', 'int8', ...
      'cpp', 'char', 'container', 'std::string');
  else
    cpp = ngen_stl_canonical_cpp(rs.elem_ngen);
    d = struct('kind', 'vector', 'prefix', ['ngen_stl_vec_', rs.elem_ngen], ...
      'ngen', rs.elem_ngen, 'cpp', cpp, 'container', ['std::vector<', cpp, '>']);
  end
end
%=============================================================================
% The fixed-width C++ type an ngen numeric element maps to, usable in the shim
% TU (which includes only the user header + <cstdint>), independent of the
% Nelson typedefs the gateway TU sees.
function cpp = ngen_stl_canonical_cpp(ngenType)
  switch ngenType
    case 'double'
      cpp = 'double';
    case 'single'
      cpp = 'float';
    case 'int8'
      cpp = 'int8_t';
    case 'int16'
      cpp = 'int16_t';
    case 'int32'
      cpp = 'int32_t';
    case 'int64'
      cpp = 'int64_t';
    case 'uint8'
      cpp = 'uint8_t';
    case 'uint16'
      cpp = 'uint16_t';
    case 'uint32'
      cpp = 'uint32_t';
    case 'uint64'
      cpp = 'uint64_t';
    otherwise
      cpp = 'double';
  end
end
%=============================================================================
% The three gateway FUNCTIONS for one accessor family: size (opaque -> int64),
% get (opaque + int64 count -> a 1-by-count element array), free (opaque -> void).
function g = ngen_stl_accessor_gateways(d, moduleName, namespace)
  g = ngen_empty_gateway_array_stl();
  % size
  s = ngen_stl_gateway_base([d.prefix, '_size'], moduleName, namespace);
  V = struct([]);
  V(1).NAME = 'h'; V(1).TYPE = 'opaque'; V(1).MODE = 'input';
  V(2).NAME = 'count'; V(2).TYPE = 'int64'; V(2).MODE = 'output';
  s.VARIABLES = V;
  g(end + 1) = s;
  % get
  ge = ngen_stl_gateway_base([d.prefix, '_get'], moduleName, namespace);
  V = struct([]);
  V(1).NAME = 'h'; V(1).TYPE = 'opaque'; V(1).MODE = 'input';
  V(2).NAME = 'n'; V(2).TYPE = 'int64'; V(2).MODE = 'input';
  V(3).NAME = 'out'; V(3).TYPE = [d.ngen, '_array']; V(3).MODE = 'output';
  V(3).DIMENSION_M = '1';
  V(3).DIMENSION_N = '*n_ptr';
  ge.VARIABLES = V;
  g(end + 1) = ge;
  % free
  fr = ngen_stl_gateway_base([d.prefix, '_free'], moduleName, namespace);
  V = struct([]);
  V(1).NAME = 'h'; V(1).TYPE = 'opaque'; V(1).MODE = 'input';
  fr.VARIABLES = V;
  g(end + 1) = fr;
end
%=============================================================================
function F = ngen_stl_gateway_base(builtin, moduleName, namespace)
  F = struct();
  F.NELSON_NAME = builtin;
  F.NELSON_NAMESPACE = namespace;
  F.MODULE_NAME = moduleName;
  F.SYMBOL = builtin;
  F.LANGUAGE = 'c';
  F.CALLING = 'byval';
  F.VARIABLES = struct([]);
end
%=============================================================================
% The extern "C" C++ bodies of one accessor family. Null handles are guarded so
% a failed (nullptr) STL return cannot dereference. 'get' copies at most n and at
% most the container size, in element order.
function lines = ngen_stl_accessor_shim(d)
  container = d.container;
  elem = d.cpp;
  lines = {};
  lines{end + 1} = ['int64_t ', d.prefix, '_size(void* h)'];
  lines{end + 1} = '{';
  lines{end + 1} = ['    if (h == nullptr) { return 0; }'];
  lines{end + 1} = ['    return (int64_t)static_cast<', container, '*>(h)->size();'];
  lines{end + 1} = '}';
  lines{end + 1} = '//=============================================================================';
  lines{end + 1} = ['void ', d.prefix, '_get(void* h, int64_t n, ', elem, '* out)'];
  lines{end + 1} = '{';
  lines{end + 1} = ['    if (h == nullptr || out == nullptr) { return; }'];
  lines{end + 1} = ['    ', container, '* c = static_cast<', container, '*>(h);'];
  lines{end + 1} = '    int64_t sz = (int64_t)c->size();';
  lines{end + 1} = '    for (int64_t i = 0; i < n && i < sz; ++i) {';
  lines{end + 1} = ['        out[i] = (', elem, ')(*c)[i];'];
  lines{end + 1} = '    }';
  lines{end + 1} = '}';
  lines{end + 1} = '//=============================================================================';
  lines{end + 1} = ['void ', d.prefix, '_free(void* h)'];
  lines{end + 1} = '{';
  lines{end + 1} = ['    delete static_cast<', container, '*>(h);'];
  lines{end + 1} = '}';
  lines{end + 1} = '//=============================================================================';
  lines = lines(:);
end
%=============================================================================
function a = ngen_empty_gateway_array_stl()
  a = struct('NELSON_NAME', {}, 'NELSON_NAMESPACE', {}, 'MODULE_NAME', {}, ...
    'SYMBOL', {}, 'LANGUAGE', {}, 'CALLING', {}, 'VARIABLES', {});
end
%=============================================================================
