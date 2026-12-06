%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Emit the write path for every 'output' VARIABLE: allocate the result ArrayOf
% and expose a native pointer to fill. Table-driven via ngen_type_info:
%   - a class with a count-based factory uses ArrayOf::<factory>(...);
%   - a class without one (logical, complex) falls back to the generic
%     allocateArrayOf(NLS_X, m*n) + owning ArrayOf(NLS_X, Dimensions, ptr).
function txt = ngen_get_output_variables_definition(NGEN_FUNCTION)
  txt = {'    // OUTPUT VARIABLES';
  ''};
  for k = NGEN_FUNCTION.VARIABLES(:)'
    if strcmp(k.MODE, 'output')
      if ngen_is_variadic(k)
        % A trailing varargout is allocated after the fixed outputs (see below).
        continue
      end
      info = ngen_type_info(k.TYPE);
      if info.is_struct
        % Transparent struct output: declare a zero-initialized C struct here
        % (before the try/call block) for the native call to fill through a
        % pointer, or - for a by-value RETURN struct - to receive the returned
        % value by assignment. The Nelson struct is built in the assign-output
        % section from its fields.
        S = ngen_struct_desc(k);
        txt{end + 1} = ['    ', S.NAME, ' ', k.NAME, '_cstruct{};'];
      elseif info.is_opaque
        % Opaque handle output: a uint64 scalar that will receive the returned
        % raw pointer (cast to uint64 at the call site).
        txt = [txt; ngen_allocate_opaque_output(k.NAME)];
      elseif info.is_array && ngen_has_nd_dimensions(k)
        % N-D output: build the result from an N-dimensional Dimensions object
        % (all entries) via the generic allocate + owning-wrap path. Only taken
        % when the optional DIMENSIONS field is present; the 2-D M/N path below
        % is left byte-identical.
        txt = [txt; ngen_allocate_owning_output_nd(info, k.NAME, ngen_get_dimensions_as_strings(k))];
      elseif info.is_array
        m = ngen_get_dimension_m_as_string(k);
        n = ngen_get_dimension_n_as_string(k);
        if ~isempty(info.matrix_factory)
          txt{end + 1} = ['    ArrayOf ', k.NAME, '_output = ArrayOf::', info.matrix_factory, '((indexType)', m, ', (indexType)', n, ');'];
          txt{end + 1} = ['    ', info.c_type, ' *',  k.NAME, '_output_ptr = (', info.c_type, '*)', k.NAME, '_output.dataPointer();'];
        else
          txt = [txt; ngen_allocate_owning_output(info, k.NAME, m, n)];
        end
      else
        if ~isempty(info.row_factory)
          txt{end + 1} = ['    ArrayOf ', k.NAME, '_output = ArrayOf::', info.row_factory, '(1);'];
          txt{end + 1} = ['    ', info.c_type, ' *',  k.NAME, '_output_ptr = (', info.c_type, '*)', k.NAME, '_output.dataPointer();'];
        else
          txt = [txt; ngen_allocate_owning_output(info, k.NAME, '1', '1')];
        end
      end
    end
  end
  % VARIADIC OUTPUT (varargout): allocate a buffer sized by the requested output
  % count (nLhs beyond the fixed outputs). ngen_nargout is the number of fixed
  % outputs preceding it. The native call fills <NAME>_output_ptr.
  vout = ngen_variadic_output_variable(NGEN_FUNCTION);
  if ~isempty(vout)
    txt = [txt; ngen_variadic_output_alloc_lines(vout, ngen_nargout(NGEN_FUNCTION))];
  end
end
%=============================================================================
% Allocate the variadic-output buffer. <NAME>_count is max(0, nLhs - NFIXED) and
% <NAME>_output_ptr borrows the buffer data, so the native call receives
% (<NAME>_output_ptr, (int)<NAME>_count).
function lines = ngen_variadic_output_alloc_lines(VARIABLE, nfixed)
  info = ngen_type_info(VARIABLE.TYPE);
  name = VARIABLE.NAME;
  nf = int2str(nfixed);
  lines = {};
  lines{end + 1} = '';
  lines{end + 1} = ['    // VARIADIC OUTPUT VARIABLE ', name, ' (varargout)'];
  lines{end + 1} = ['    indexType ', name, '_count = (nLhs > ', nf, ') ? (indexType)(nLhs - ', nf, ') : (indexType)0;'];
  lines{end + 1} = ['    std::vector<', info.c_type, '> ', name, '_buffer((size_t)', name, '_count);'];
  lines{end + 1} = ['    ', info.c_type, '* ', name, '_output_ptr = ', name, '_buffer.data();'];
  lines = lines(:);
end
%=============================================================================
% Generic allocate + owning-wrap for a class with no count-based factory
% (logical, dcomplex, scomplex). The buffer is handed to the wrapping ArrayOf
% (ref-counted) and must not be freed.
function lines = ngen_allocate_owning_output(info, NAME, m, n)
  lines = {};
  lines{end + 1} = ['    ', info.c_type, ' *', NAME, '_output_ptr = (', info.c_type, '*)ArrayOf::allocateArrayOf(', info.nelson_type, ', (indexType)', m, ' * (indexType)', n, ', stringVector(), true);'];
  lines{end + 1} = ['    ArrayOf ', NAME, '_output(', info.nelson_type, ', Dimensions((indexType)', m, ', (indexType)', n, '), (void*)', NAME, '_output_ptr);'];
  lines = lines(:);
end
%=============================================================================
% Allocate the uint64 scalar that receives an opaque handle return value. The
% owning-wrap keeps the single-element buffer ref-counted (never freed here).
function lines = ngen_allocate_opaque_output(NAME)
  lines = {};
  lines{end + 1} = ['    uint64 *', NAME, '_output_ptr = (uint64*)ArrayOf::allocateArrayOf(NLS_UINT64, (indexType)1, stringVector(), true);'];
  lines{end + 1} = ['    ArrayOf ', NAME, '_output(NLS_UINT64, Dimensions((indexType)1, (indexType)1), (void*)', NAME, '_output_ptr);'];
  lines = lines(:);
end
%=============================================================================
% True when VARIABLE carries the optional N-D DIMENSIONS field (a cell/array of
% dimension expressions). When present it supersedes DIMENSION_M / DIMENSION_N.
function tf = ngen_has_nd_dimensions(VARIABLE)
  tf = isfield(VARIABLE, 'DIMENSIONS') && ~isempty(VARIABLE.DIMENSIONS);
end
%=============================================================================
% N-D allocate + owning-wrap: an N-dimensional Dimensions object built from all
% the dimension expressions, with the element count as their product. Works for
% every class (factory or not), so N-D output is uniform.
function lines = ngen_allocate_owning_output_nd(info, NAME, dimStrings)
  vec = ngen_nd_dims_vector(dimStrings);
  prod = ngen_nd_dims_product(dimStrings);
  lines = {};
  lines{end + 1} = ['    ', info.c_type, ' *', NAME, '_output_ptr = (', info.c_type, '*)ArrayOf::allocateArrayOf(', info.nelson_type, ', ', prod, ', stringVector(), true);'];
  lines{end + 1} = ['    ArrayOf ', NAME, '_output(', info.nelson_type, ', Dimensions({', vec, '}), (void*)', NAME, '_output_ptr);'];
  lines = lines(:);
end
%=============================================================================
% "(indexType)d0, (indexType)d1, ..." for the Dimensions vector constructor.
function s = ngen_nd_dims_vector(dimStrings)
  parts = cell(1, numel(dimStrings));
  for k = 1:numel(dimStrings)
    parts{k} = ['(indexType)', dimStrings{k}];
  end
  s = strjoin(parts, ', ');
end
%=============================================================================
% "(indexType)d0 * (indexType)d1 * ..." for the element-count argument.
function s = ngen_nd_dims_product(dimStrings)
  parts = cell(1, numel(dimStrings));
  for k = 1:numel(dimStrings)
    parts{k} = ['(indexType)', dimStrings{k}];
  end
  s = strjoin(parts, ' * ');
end
%=============================================================================
