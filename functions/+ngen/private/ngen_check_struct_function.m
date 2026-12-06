%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
function r = ngen_check_struct_function(NGEN_FUNCTION)
  r = false;
  supported_names = {'NELSON_NAME'; 'MODULE_NAME'; 'SYMBOL'; 'LANGUAGE'; 'VARIABLES'};
  r = all(isfield(NGEN_FUNCTION, supported_names));
  if r == true
    if ~ischar(NGEN_FUNCTION.NELSON_NAME)
      r = false;
      return;
    end
    if ~ischar(NGEN_FUNCTION.SYMBOL)
      r = false;
      return;
    end
    if ~ischar(NGEN_FUNCTION.MODULE_NAME)
      r = false;
      return;
    end
    if ~ischar(NGEN_FUNCTION.LANGUAGE)
      r = false;
      return;
    end
    if ~isstruct(NGEN_FUNCTION.VARIABLES)
      r = false;
      return;
    end
    if ~ngen_is_valid_cpp_identifier(NGEN_FUNCTION.NELSON_NAME)
      r = false;
      return;
    end
    if ~ngen_is_valid_cpp_identifier(NGEN_FUNCTION.MODULE_NAME)
      r = false;
      return;
    end
    if ~ngen_is_valid_cpp_identifier(NGEN_FUNCTION.SYMBOL)
      r = false;
      return;
    end
    if isfield(NGEN_FUNCTION, 'NELSON_NAMESPACE') && ~isempty(NGEN_FUNCTION.NELSON_NAMESPACE)
      if ~ischar(NGEN_FUNCTION.NELSON_NAMESPACE) || ~ngen_is_valid_cpp_identifier(NGEN_FUNCTION.NELSON_NAMESPACE)
        r = false;
        return;
      end
    end
    % Supported native languages. 'c'/'fortran' are the historical pair;
    % 'cpp'/'rust' bind through the SAME extern "C" (C-linkage) path as 'c' - the
    % native symbol must be declared extern "C" (C++) or #[no_mangle] extern "C"
    % (Rust). True C++ name mangling / overloads are out of scope.
    if ~any(strcmp(NGEN_FUNCTION.LANGUAGE, {'c', 'fortran', 'cpp', 'rust'}))
      r = false;
      return;
    end
    % Optional per-function calling convention. Absent or empty defaults to
    % 'byref' (the historical Fortran/by-reference ABI). 'byval' selects the
    % ordinary C native ABI (scalar inputs by value, return value captured).
    if isfield(NGEN_FUNCTION, 'CALLING') && ~isempty(NGEN_FUNCTION.CALLING)
      if ~ischar(NGEN_FUNCTION.CALLING)
        r = false;
        return;
      end
      if ~strcmp(NGEN_FUNCTION.CALLING, 'byref') && ~strcmp(NGEN_FUNCTION.CALLING, 'byval')
        error('ngen:invalidCallingConvention', 'CALLING must be ''byref'' or ''byval''.');
      end
    end
    for variable = NGEN_FUNCTION.VARIABLES(:)'
      if ~ngen_is_valid_variable(variable)
        r = false;
        return;
      end
    end
    % Cross-variable variadic layout: at most one varargin and one varargout,
    % each the LAST of its positional group.
    if ~ngen_valid_variadic_layout(NGEN_FUNCTION.VARIABLES)
      r = false;
      return;
    end
    % Cross-variable name-value layout: options are trailing (no fixed positional
    % input after an option) and are never mixed with a variadic input.
    if ~ngen_valid_namevalue_layout(NGEN_FUNCTION.VARIABLES)
      r = false;
      return;
    end
    % Cross-variable inferred-dimension check: every COUNTOF must name an existing
    % companion array VARIABLE (an input / in_out array), never itself.
    if ~ngen_valid_inferred_dimensions(NGEN_FUNCTION.VARIABLES)
      r = false;
      return;
    end
  end
end
%=============================================================================
% Validate every COUNTOF reference: the named companion must be another VARIABLE
% of the function that is an array input / in_out (its element count is the
% inferred length). A function with no COUNTOF variable always passes.
function ok = ngen_valid_inferred_dimensions(VARIABLES)
  ok = false;
  for k = VARIABLES(:)'
    if ~ngen_is_inferred_dimension(k)
      continue;
    end
    companion = char(k.COUNTOF);
    if strcmp(companion, k.NAME)
      return;
    end
    found = false;
    for j = VARIABLES(:)'
      if ~strcmp(j.NAME, companion)
        continue;
      end
      if ~(strcmp(j.MODE, 'input') || strcmp(j.MODE, 'in_out'))
        return;
      end
      jinfo = ngen_type_info(j.TYPE);
      if ~jinfo.is_array
        return;
      end
      found = true;
      break;
    end
    if ~found
      return;
    end
  end
  ok = true;
end
%=============================================================================
% Validate the placement of any NAME-VALUE options: every option must follow the
% fixed positional inputs (no fixed input / in_out after an option) and options
% must not be mixed with a variadic input in the same function (pick one). A
% descriptor with no name-value option always passes.
function ok = ngen_valid_namevalue_layout(VARIABLES)
  ok = false;
  seenOption = false;
  hasOption = false;
  hasVariadicInput = false;
  for k = VARIABLES(:)'
    isFixedIn = (strcmp(k.MODE, 'input') || strcmp(k.MODE, 'in_out')) ...
      && ~ngen_is_namevalue(k) && ~ngen_is_variadic(k) && ~ngen_is_inferred_dimension(k);
    if seenOption && isFixedIn
      return;
    end
    if strcmp(k.MODE, 'input') && ngen_is_namevalue(k)
      hasOption = true;
      seenOption = true;
    end
    if strcmp(k.MODE, 'input') && ngen_is_variadic(k)
      hasVariadicInput = true;
    end
  end
  if hasOption && hasVariadicInput
    return;
  end
  ok = true;
end
%=============================================================================
% Validate the placement of any VARIADIC variables: at most one variadic input
% and one variadic output, and each must be the last of its positional group (no
% further input/in_out after a varargin, no further output/in_out after a
% varargout). A descriptor with no variadic variable always passes.
function ok = ngen_valid_variadic_layout(VARIABLES)
  ok = false;
  nVin = 0;
  nVout = 0;
  seenVin = false;
  seenVout = false;
  for k = VARIABLES(:)'
    isIn = strcmp(k.MODE, 'input') || strcmp(k.MODE, 'in_out');
    isOut = strcmp(k.MODE, 'output') || strcmp(k.MODE, 'in_out');
    if seenVin && isIn
      return;
    end
    if seenVout && isOut
      return;
    end
    if ngen_is_variadic(k)
      if strcmp(k.MODE, 'input')
        nVin = nVin + 1;
        seenVin = true;
      elseif strcmp(k.MODE, 'output')
        nVout = nVout + 1;
        seenVout = true;
      end
    end
  end
  ok = (nVin <= 1) && (nVout <= 1);
end
%=============================================================================
function r = ngen_is_valid_variable(VARIABLE)
  r = false;
  required_fields = {'NAME'; 'TYPE'; 'MODE'};
  if ~all(isfield(VARIABLE, required_fields))
    return;
  end
  if ~ischar(VARIABLE.NAME) || ~ischar(VARIABLE.TYPE) || ~ischar(VARIABLE.MODE)
    return;
  end
  if ~ngen_is_valid_cpp_identifier(VARIABLE.NAME)
    return;
  end
  if ~any(strcmp(VARIABLE.TYPE, ngen_supported_types()))
    return;
  end
  if ~any(strcmp(VARIABLE.MODE, {'input'; 'output'; 'in_out'; 'local'}))
    return;
  end
  if ngen_is_variadic(VARIABLE)
    % A variadic is a trailing varargin (MODE input) or varargout (MODE output)
    % of a single SCALAR numeric class: never in_out / local, never array /
    % character / complex / opaque / struct, and the class must have a plain
    % scalar constructor (used to build each varargout element). Array-of and
    % ragged variadics are out of scope this phase.
    if ~any(strcmp(VARIABLE.MODE, {'input'; 'output'}))
      return;
    end
    vinfo = ngen_type_info(VARIABLE.TYPE);
    if vinfo.is_array || vinfo.is_char || vinfo.is_complex || vinfo.is_opaque || vinfo.is_struct
      return;
    end
    if isempty(vinfo.scalar_ctor)
      return;
    end
  end
  if ngen_is_namevalue(VARIABLE)
    % A name-value option is a trailing named input (MODE input) of a single
    % SCALAR numeric / logical / char class (never array / complex / opaque /
    % struct), and it must carry a DEFAULT. It is never variadic at the same time.
    if ~strcmp(VARIABLE.MODE, 'input')
      return;
    end
    if ngen_is_variadic(VARIABLE)
      return;
    end
    nvinfo = ngen_type_info(VARIABLE.TYPE);
    if nvinfo.is_array || nvinfo.is_complex || nvinfo.is_opaque || nvinfo.is_struct
      return;
    end
    if ~isfield(VARIABLE, 'DEFAULT') || isempty(VARIABLE.DEFAULT)
      return;
    end
  end
  if ngen_is_inferred_dimension(VARIABLE)
    % An inferred-length parameter (COUNTOF) is a scalar numeric length forwarded
    % to the native call and computed from a companion array's element count. It
    % is a positional-crossing input of a scalar numeric class (never array /
    % character / complex / opaque / struct), and never variadic / name-value.
    if ~strcmp(VARIABLE.MODE, 'input')
      return;
    end
    if ngen_is_variadic(VARIABLE) || ngen_is_namevalue(VARIABLE)
      return;
    end
    idinfo = ngen_type_info(VARIABLE.TYPE);
    if idinfo.is_array || idinfo.is_char || idinfo.is_complex || idinfo.is_opaque || idinfo.is_struct
      return;
    end
    if ~ischar(VARIABLE.COUNTOF) || ~ngen_is_valid_cpp_identifier(VARIABLE.COUNTOF)
      return;
    end
  end
  if strcmp(VARIABLE.TYPE, 'character') && ~strcmp(VARIABLE.MODE, 'input')
    return;
  end
  if strcmp(VARIABLE.TYPE, 'struct')
    % A transparent struct is an input / output / in_out parameter (never a
    % scratch local) and must carry a valid STRUCT descriptor.
    if strcmp(VARIABLE.MODE, 'local')
      return;
    end
    try
      ngen_struct_desc(VARIABLE);
    catch
      return;
    end
    r = true;
    return;
  end
  info = ngen_type_info(VARIABLE.TYPE);
  % Optional N-D DIMENSIONS field: a cell/array of dimension expressions
  % (length >= 1). When present it supersedes DIMENSION_M / DIMENSION_N and
  % satisfies the "output array needs a shape" requirement below.
  hasND = isfield(VARIABLE, 'DIMENSIONS') && ~isempty(VARIABLE.DIMENSIONS);
  if hasND && ~ngen_is_valid_dimensions(VARIABLE.DIMENSIONS)
    return;
  end
  if info.is_array && strcmp(VARIABLE.MODE, 'output') && ~hasND
    if ~isfield(VARIABLE, 'DIMENSION_M') || ~isfield(VARIABLE, 'DIMENSION_N')
      return;
    end
    if isempty(VARIABLE.DIMENSION_M) || isempty(VARIABLE.DIMENSION_N)
      return;
    end
  end
  r = true;
end
%=============================================================================
% Validate an optional N-D DIMENSIONS field: a non-empty cell array or numeric
% vector (or a bare text scalar for a single dimension). Every entry must be a
% numeric scalar (a literal length) or a non-empty text expression (a native
% dimension variable). Only the shape/type is checked here, not the meaning.
function r = ngen_is_valid_dimensions(D)
  r = false;
  if iscell(D)
    if isempty(D)
      return;
    end
    for k = 1:numel(D)
      v = D{k};
      if isnumeric(v) && isscalar(v)
        continue;
      end
      if ischar(v) && ~isempty(v)
        continue;
      end
      if isStringScalar(v) && strlength(v) > 0
        continue;
      end
      return;
    end
    r = true;
  elseif isnumeric(D)
    r = ~isempty(D);
  elseif ischar(D)
    r = ~isempty(D);
  elseif isStringScalar(D)
    r = strlength(D) > 0;
  end
end
%=============================================================================
function r = ngen_is_valid_cpp_identifier(txt)
  r = ischar(txt) && ~isempty(txt) && ~isempty(regexp(txt, '^[A-Za-z_][A-Za-z0-9_]*$', 'once'));
end
%=============================================================================
