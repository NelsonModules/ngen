%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% info = ngen_cblocks_native_type(NGENTYPE)
%   Map an ngen descriptor TYPE onto the C by-value scalar type an nflow block
%   handler casts to when it calls a linked native symbol. nflow signals are
%   doubles, so only real-valued scalar types are expressible as a simple
%   algebraic block port; arrays, strings, opaque handles and complex scalars
%   are not.
%
%   Returns a struct with fields:
%     .isScalar  logical, true when NGENTYPE is a real scalar carried by a port
%     .cType     the C type spelling to cast to (e.g. 'double', 'int32_t'),
%                '' when .isScalar is false
function info = ngen_cblocks_native_type(ngenType)
  info = struct('isScalar', false, 'cType', '');
  switch char(ngenType)
    case 'double'
      info = ngen_scalar('double');
    case 'single'
      info = ngen_scalar('float');
    case 'int8'
      info = ngen_scalar('int8_t');
    case 'int16'
      info = ngen_scalar('int16_t');
    case 'int32'
      info = ngen_scalar('int32_t');
    case 'int64'
      info = ngen_scalar('int64_t');
    case 'uint8'
      info = ngen_scalar('uint8_t');
    case 'uint16'
      info = ngen_scalar('uint16_t');
    case 'uint32'
      info = ngen_scalar('uint32_t');
    case 'uint64'
      info = ngen_scalar('uint64_t');
    case 'logical'
      info = ngen_scalar('bool');
    otherwise
      % '*_array' (buffers), 'character' (strings), 'opaque' (handles) and
      % 'scomplex' / 'dcomplex' (complex) are not real scalar ports.
      info = struct('isScalar', false, 'cType', '');
  end
end
%=============================================================================
function info = ngen_scalar(cType)
  info = struct('isScalar', true, 'cType', cType);
end
%=============================================================================
