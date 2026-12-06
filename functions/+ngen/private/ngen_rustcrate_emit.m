%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% emitted = ngen_rustcrate_emit(NAME, DESCRIPTORS, CRATETYPES, META)
%   Build the Rust crate text for ngen.rustcrate: the Cargo.toml (a cellstr in
%   .cargoToml) and the src/lib.rs (a cellstr in .libRs) plus a per-function
%   report (.functions: symbol / signature / supported / reason). Each bindable,
%   by-value function becomes a '#[no_mangle] pub extern "C" fn' stub whose
%   signature mirrors the C by-value ABI (scalars by value, arrays as raw
%   pointers, char as *const c_char, opaque handle as *mut c_void). A function
%   outside that scope (by-reference ABI, variadic, struct/complex, char output)
%   is emitted as a COMMENTED stub naming the reason, so the crate always builds.
function emitted = ngen_rustcrate_emit(NAME, DESCRIPTORS, CRATETYPES, META)
  name = char(NAME);
  ver = ngen_version();

  functions = struct('symbol', {}, 'signature', {}, 'supported', {}, 'reason', {});
  body = {};
  for k = 1:numel(DESCRIPTORS)
    f = DESCRIPTORS(k);
    entry = ngen_rustcrate_one_function(f);
    functions(end + 1) = entry; %#ok<AGROW>
    if entry.supported
      body{end + 1} = ''; %#ok<AGROW>
      body{end + 1} = ['/// ', ngen_rustcrate_doc_line(f)]; %#ok<AGROW>
      body{end + 1} = '#[no_mangle]'; %#ok<AGROW>
      body{end + 1} = [entry.signature, ' {']; %#ok<AGROW>
      body{end + 1} = ['    // TODO: implement ', entry.symbol, '.']; %#ok<AGROW>
      body{end + 1} = ['    unimplemented!("', entry.symbol, ' is an ngen-generated stub; fill in the body")']; %#ok<AGROW>
      body{end + 1} = '}'; %#ok<AGROW>
    else
      body{end + 1} = ''; %#ok<AGROW>
      body{end + 1} = ['// SKIPPED ', entry.symbol, ': ', entry.reason]; %#ok<AGROW>
      body{end + 1} = ['// (ngen.rustcrate scope is extern "C" scalar / array signatures; ', ...
        'fill this in by hand)']; %#ok<AGROW>
    end
  end

  emitted = struct();
  emitted.functions = functions;
  emitted.cargoToml = ngen_rustcrate_cargo_toml(name, CRATETYPES, META, ver);
  emitted.libRs = ngen_rustcrate_lib_rs(name, ver, body);
end
%=============================================================================
% Classify and, when supported, build the Rust extern "C" signature of ONE
% function. Returns symbol / signature / supported / reason.
function entry = ngen_rustcrate_one_function(f)
  symbol = char(f.SYMBOL);
  entry = struct('symbol', symbol, 'signature', '', 'supported', false, 'reason', '');

  if ~strcmp(ngen_calling(f), 'byval')
    entry.reason = 'the by-reference (Fortran) ABI is out of scope; use the by-value C ABI';
    return
  end

  [retIdx, ~] = ngen_byval_return_variable(f);
  retRust = '';
  if retIdx > 0
    rr = ngen_rustcrate_return_type(f.VARIABLES(retIdx));
    if ~rr.ok
      entry.reason = ['return ', rr.reason];
      return
    end
    retRust = rr.rust;
  end

  params = {};
  idx = 0;
  for v = f.VARIABLES(:)'
    idx = idx + 1;
    if idx == retIdx
      continue
    end
    if ngen_is_variadic(v)
      entry.reason = 'variadic (varargin / varargout) is out of scope for the Rust scaffold';
      return
    end
    pr = ngen_rustcrate_param_type(v);
    if ~pr.ok
      entry.reason = ['parameter ''', char(v.NAME), ''' ', pr.reason];
      return
    end
    params{end + 1} = [ngen_rustcrate_ident(v.NAME), ': ', pr.rust]; %#ok<AGROW>
  end

  sig = ['pub extern "C" fn ', symbol, '(', strjoin(params, ', '), ')'];
  if ~isempty(retRust)
    sig = [sig, ' -> ', retRust];
  end
  entry.signature = sig;
  entry.supported = true;
end
%=============================================================================
% Map a scalar (non-array) return VARIABLE onto a Rust scalar type.
function rr = ngen_rustcrate_return_type(v)
  rr = struct('ok', false, 'rust', '', 'reason', '');
  info = ngen_type_info(v.TYPE);
  if info.is_struct
    rr.reason = 'is a struct (Rust structs are out of scope)';
    return
  end
  if info.is_complex
    rr.reason = 'is a complex scalar (out of scope)';
    return
  end
  rust = ngen_rustcrate_scalar_type(v.TYPE);
  if isempty(rust)
    rr.reason = ['type ''', char(v.TYPE), ''' is not a supported Rust return type'];
    return
  end
  rr.ok = true;
  rr.rust = rust;
end
%=============================================================================
% Map a parameter VARIABLE onto a Rust extern "C" parameter type.
function pr = ngen_rustcrate_param_type(v)
  pr = struct('ok', false, 'rust', '', 'reason', '');
  info = ngen_type_info(v.TYPE);
  MODE = char(v.MODE);
  if info.is_opaque
    pr.ok = true;
    pr.rust = '*mut c_void';
    return
  end
  if info.is_struct
    pr.reason = 'is a struct (Rust structs are out of scope)';
    return
  end
  if info.is_complex
    pr.reason = 'is a complex scalar (out of scope)';
    return
  end
  if info.is_char
    if strcmp(MODE, 'input')
      pr.ok = true;
      pr.rust = '*const c_char';
    else
      pr.reason = 'is a non-input char (out of scope)';
    end
    return
  end
  base = ngen_rustcrate_strip_array(char(v.TYPE));
  rust = ngen_rustcrate_scalar_type(base);
  if isempty(rust)
    pr.reason = ['type ''', char(v.TYPE), ''' is not supported'];
    return
  end
  if info.is_array
    if strcmp(MODE, 'input')
      pr.ok = true;
      pr.rust = ['*const ', rust];
    else
      pr.ok = true;
      pr.rust = ['*mut ', rust];
    end
    return
  end
  % Plain scalar, passed by value.
  pr.ok = true;
  pr.rust = rust;
end
%=============================================================================
% Rust scalar type for an ngen base TYPE token (no '_array' suffix). '' when the
% type has no plain Rust scalar spelling (character / complex / opaque / struct).
function rust = ngen_rustcrate_scalar_type(base)
  switch char(base)
    case 'double'
      rust = 'f64';
    case 'single'
      rust = 'f32';
    case 'logical'
      rust = 'bool';
    case {'int8'}
      rust = 'i8';
    case {'int16'}
      rust = 'i16';
    case {'int32', 'integer'}
      rust = 'i32';
    case {'int64'}
      rust = 'i64';
    case {'uint8'}
      rust = 'u8';
    case {'uint16'}
      rust = 'u16';
    case {'uint32'}
      rust = 'u32';
    case {'uint64'}
      rust = 'u64';
    otherwise
      rust = '';
  end
end
%=============================================================================
function base = ngen_rustcrate_strip_array(t)
  base = t;
  suffix = '_array';
  if numel(t) > numel(suffix) && strcmp(t(end - numel(suffix) + 1:end), suffix)
    base = t(1:end - numel(suffix));
  end
end
%=============================================================================
% Sanitize a variable NAME into a valid, lowercase-safe Rust identifier fragment.
function id = ngen_rustcrate_ident(nameIn)
  id = regexprep(char(nameIn), '[^A-Za-z0-9_]', '_');
  if isempty(id) || ~isempty(regexp(id(1), '[0-9]', 'once'))
    id = ['a_', id];
  end
end
%=============================================================================
function line = ngen_rustcrate_doc_line(f)
  nm = char(f.NELSON_NAME);
  sym = char(f.SYMBOL);
  if isempty(nm)
    nm = sym;
  end
  line = [nm, ': TODO implement (mirrors C symbol `', sym, '`).'];
end
%=============================================================================
% The Cargo.toml lines.
function L = ngen_rustcrate_cargo_toml(name, crateTypes, meta, ver)
  version = '0.1.0';
  if isstruct(meta) && isfield(meta, 'Version') && ~isempty(meta.Version)
    version = char(meta.Version);
  end
  ctypes = {};
  for k = 1:numel(crateTypes)
    ctypes{end + 1} = ['"', crateTypes{k}, '"']; %#ok<AGROW>
  end
  L = {};
  L{end + 1} = ['# Generated by ngen ', ver, ' (ngen.rustcrate).'];
  L{end + 1} = '[package]';
  L{end + 1} = ['name = "', name, '"'];
  L{end + 1} = ['version = "', version, '"'];
  L{end + 1} = 'edition = "2021"';
  if isstruct(meta) && isfield(meta, 'Author') && ~isempty(meta.Author)
    L{end + 1} = ['authors = ["', char(meta.Author), '"]'];
  end
  if isstruct(meta) && isfield(meta, 'License') && ~isempty(meta.License)
    L{end + 1} = ['license = "', char(meta.License), '"'];
  end
  if isstruct(meta) && isfield(meta, 'Description') && ~isempty(meta.Description)
    L{end + 1} = ['description = "', char(meta.Description), '"'];
  end
  L{end + 1} = '';
  L{end + 1} = '[lib]';
  L{end + 1} = ['name = "', strrep(name, '-', '_'), '"'];
  L{end + 1} = ['crate-type = [', strjoin(ctypes, ', '), ']'];
  L = L(:);
end
%=============================================================================
% The src/lib.rs lines.
function L = ngen_rustcrate_lib_rs(name, ver, body)
  L = {};
  L{end + 1} = '//=============================================================================';
  L{end + 1} = ['// Generated by ngen ', ver, ' (ngen.rustcrate) - fill in the stub bodies.'];
  L{end + 1} = ['// Rust cdylib/staticlib exposing extern "C" entry points for the "', name, '" module.'];
  L{end + 1} = '// Each function is bound into Nelson through ngen.extension / ngen.gateway with';
  L{end + 1} = '// LANGUAGE = ''rust'' (the same extern "C" C-linkage path as a C library).';
  L{end + 1} = '// LICENCE_BLOCK_BEGIN';
  L{end + 1} = '// SPDX-License-Identifier: LGPL-3.0-or-later';
  L{end + 1} = '// LICENCE_BLOCK_END';
  L{end + 1} = '//=============================================================================';
  L{end + 1} = '#[allow(unused_imports)]';
  L{end + 1} = 'use std::os::raw::{c_char, c_void};';
  for k = 1:numel(body)
    L{end + 1} = body{k}; %#ok<AGROW>
  end
  L{end + 1} = '';
  L = L(:);
end
%=============================================================================
