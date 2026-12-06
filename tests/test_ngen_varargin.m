%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% ngen.gateway variadic support: a descriptor may declare a trailing VARIADIC
% input (varargin) and/or a trailing VARIADIC output (varargout) of a scalar
% numeric TYPE. The generated builtin uses a nargin/nargout RANGE, collects the
% variadic tail into a std::vector buffer, and forwards (buffer, count) to the
% native symbol. A non-variadic function's output is unchanged. A tier-2 gated
% build compiles a real sum-of-N-doubles builtin and drives it from Nelson.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
% (1) VARIADIC INPUT (varargin): a fixed scalar followed by a variadic double.
work = ngen_vfwd([tempdir(), 'ngen_varargin_', createGUID()]);
mkdir(work);
try
  F = struct();
  F.NELSON_NAME = 'vsum'; F.NELSON_NAMESPACE = 'Vmod'; F.MODULE_NAME = 'vmod';
  F.SYMBOL = 'c_vsum'; F.LANGUAGE = 'c'; F.CALLING = 'byval';
  F.VARIABLES = struct([]);
  % VARIADIC set EXPLICITLY on every element (nested struct-array growth
  % propagates the last-set field value, so an implicit/absent flag is unsafe).
  F.VARIABLES(1).NAME = 'scale';  F.VARIABLES(1).TYPE = 'double'; F.VARIABLES(1).MODE = 'input';  F.VARIABLES(1).VARIADIC = false;
  F.VARIABLES(2).NAME = 'values'; F.VARIABLES(2).TYPE = 'double'; F.VARIABLES(2).MODE = 'input';  F.VARIABLES(2).VARIADIC = true;
  F.VARIABLES(3).NAME = 'result'; F.VARIABLES(3).TYPE = 'double'; F.VARIABLES(3).MODE = 'output'; F.VARIABLES(3).VARIADIC = false;
  ngen.gateway(F, work);
  cpp = fileread([work, '/vsumBuiltin.cpp']);
  gw = fileread([work, '/Gateway.cpp']);

  % nargin range: lower bound is the ONE fixed input, no upper bound (2-arg form).
  assert_istrue(contains(cpp, 'nargincheck(argIn, 1);'));
  assert_isfalse(contains(cpp, 'nargincheck(argIn, 1, 1);'));
  % result is an ordinary scalar output (bounded nargout).
  assert_istrue(contains(cpp, 'nargoutcheck(nLhs, 0, 1);'));
  % The variadic tail is collected from index 1 (after the fixed input).
  assert_istrue(contains(cpp, '// VARIADIC INPUT VARIABLE values (varargin)'));
  assert_istrue(contains(cpp, 'indexType values_count = (indexType)argIn.size() - (indexType)1;'));
  assert_istrue(contains(cpp, 'std::vector<double> values_buffer'));
  assert_istrue(contains(cpp, 'values_elem.promoteType(NLS_DOUBLE);'));
  assert_istrue(contains(cpp, 'double* values_ptr = values_buffer.data();'));
  assert_istrue(contains(cpp, '#include <vector>'));
  % The extern signature forwards the fixed scalar by value, then the variadic
  % tail as (const double* buffer, int count).
  assert_istrue(contains(cpp, 'extern double c_vsum ( double SCALE,const double *VALUES, int VALUES_count);'));
  assert_istrue(contains(cpp, 'c_vsum ( *scale_ptr, values_ptr, (int)values_count);'));
  % The gateway table marks nargin unbounded (-1), nargout fixed (1).
  assert_istrue(contains(gw, ', 1, -1, CPP_BUILTIN }'));
  rmdir(work, 's');
catch ex
  if isdir(work), rmdir(work, 's'); end
  rethrow(ex);
end
%=============================================================================
% (2) VARIADIC OUTPUT (varargout): a fixed scalar input, a variadic double out.
work = ngen_vfwd([tempdir(), 'ngen_varargout_', createGUID()]);
mkdir(work);
try
  G = struct();
  G.NELSON_NAME = 'vspread'; G.NELSON_NAMESPACE = 'Vmod'; G.MODULE_NAME = 'vmod';
  G.SYMBOL = 'c_vspread'; G.LANGUAGE = 'c'; G.CALLING = 'byref';
  G.VARIABLES = struct([]);
  G.VARIABLES(1).NAME = 'seed'; G.VARIABLES(1).TYPE = 'double'; G.VARIABLES(1).MODE = 'input';  G.VARIABLES(1).VARIADIC = false;
  G.VARIABLES(2).NAME = 'outs'; G.VARIABLES(2).TYPE = 'double'; G.VARIABLES(2).MODE = 'output'; G.VARIABLES(2).VARIADIC = true;
  ngen.gateway(G, work);
  cpp = fileread([work, '/vspreadBuiltin.cpp']);
  gw = fileread([work, '/Gateway.cpp']);

  % nargout range: at least the zero fixed outputs, no upper bound (2-arg form).
  assert_istrue(contains(cpp, 'nargoutcheck(nLhs, 0);'));
  assert_isfalse(contains(cpp, 'nargoutcheck(nLhs, 0, 0);'));
  assert_istrue(contains(cpp, 'nargincheck(argIn, 1, 1);'));
  % The variadic output buffer is sized by nLhs beyond the fixed outputs (0).
  assert_istrue(contains(cpp, '// VARIADIC OUTPUT VARIABLE outs (varargout)'));
  assert_istrue(contains(cpp, 'indexType outs_count = (nLhs > 0) ? (indexType)(nLhs - 0) : (indexType)0;'));
  assert_istrue(contains(cpp, 'double* outs_output_ptr = outs_buffer.data();'));
  % Each element is pushed as a scalar output.
  assert_istrue(contains(cpp, 'retval << ArrayOf::doubleScalar(outs_buffer[(size_t)outs_k]);'));
  % The extern signature forwards (double* buffer, int count).
  assert_istrue(contains(cpp, 'double *OUTS, int OUTS_count'));
  assert_istrue(contains(cpp, 'outs_output_ptr, (int)outs_count'));
  % The gateway table marks nargout unbounded (-1), nargin fixed (1).
  assert_istrue(contains(gw, ', -1, 1, CPP_BUILTIN }'));
  rmdir(work, 's');
catch ex
  if isdir(work), rmdir(work, 's'); end
  rethrow(ex);
end
%=============================================================================
% (3) NON-VARIADIC output is UNCHANGED: a plain two-input function keeps the
% bounded nargin/nargout form and pulls in no variadic machinery.
work = ngen_vfwd([tempdir(), 'ngen_novariadic_', createGUID()]);
mkdir(work);
try
  P = struct();
  P.NELSON_NAME = 'padd'; P.NELSON_NAMESPACE = 'Vmod'; P.MODULE_NAME = 'vmod';
  P.SYMBOL = 'c_padd'; P.LANGUAGE = 'c'; P.CALLING = 'byval';
  P.VARIABLES = struct([]);
  P.VARIABLES(1).NAME = 'A'; P.VARIABLES(1).TYPE = 'double'; P.VARIABLES(1).MODE = 'input';
  P.VARIABLES(2).NAME = 'B'; P.VARIABLES(2).TYPE = 'double'; P.VARIABLES(2).MODE = 'input';
  P.VARIABLES(3).NAME = 'R'; P.VARIABLES(3).TYPE = 'double'; P.VARIABLES(3).MODE = 'output';
  ngen.gateway(P, work);
  cpp = fileread([work, '/paddBuiltin.cpp']);
  assert_istrue(contains(cpp, 'nargincheck(argIn, 2, 2);'));
  assert_istrue(contains(cpp, 'nargoutcheck(nLhs, 0, 1);'));
  assert_isfalse(contains(cpp, 'varargin'));
  assert_isfalse(contains(cpp, 'varargout'));
  assert_isfalse(contains(cpp, '#include <vector>'));
  assert_isfalse(contains(cpp, '_count'));
  rmdir(work, 's');
catch ex
  if isdir(work), rmdir(work, 's'); end
  rethrow(ex);
end
%=============================================================================
% (4) An invalid variadic layout is rejected (a fixed input after a varargin).
work = ngen_vfwd([tempdir(), 'ngen_varbad_', createGUID()]);
mkdir(work);
try
  B = struct();
  B.NELSON_NAME = 'vbad'; B.NELSON_NAMESPACE = 'Vmod'; B.MODULE_NAME = 'vmod';
  B.SYMBOL = 'c_vbad'; B.LANGUAGE = 'c'; B.CALLING = 'byval';
  B.VARIABLES = struct([]);
  B.VARIABLES(1).NAME = 'vals'; B.VARIABLES(1).TYPE = 'double'; B.VARIABLES(1).MODE = 'input';  B.VARIABLES(1).VARIADIC = true;
  B.VARIABLES(2).NAME = 'tail'; B.VARIABLES(2).TYPE = 'double'; B.VARIABLES(2).MODE = 'input';  B.VARIABLES(2).VARIADIC = false;
  failed = false;
  try
    ngen.gateway(B, work);
  catch
    failed = true;
  end
  assert_istrue(failed);
  rmdir(work, 's');
catch ex
  if isdir(work), rmdir(work, 's'); end
  rethrow(ex);
end
%=============================================================================
% (5) TIER-2 GATED BUILD: a real sum-of-N-doubles variadic builtin, driven from
% Nelson with 0, 1 and several trailing arguments. Skips cleanly with no
% toolchain (ngen.build raises ngen:toolchainNotFound).
NAME = 'vbuild';
parent = ngen_vfwd([tempdir(), 'ngen_vbuild_', createGUID()]);
loaded = false;
try
  mkdir(parent);
  created = ngen_vfwd(ngen.module(NAME, parent, 'Kind', 'builtin'));

  % Native symbol: sum of N doubles (the variadic tail + its count).
  filewrite([created, '/builtin/cpp/c_vsumN.c'], { ...
    'double c_vsumN(const double *values, int count)', ...
    '{', ...
    '    double s = 0.0;', ...
    '    int i;', ...
    '    for (i = 0; i < count; i++) { s += values[i]; }', ...
    '    return s;', ...
    '}' });

  F = struct();
  F.NELSON_NAME = [NAME, '_sumN']; F.NELSON_NAMESPACE = 'Vbuild'; F.MODULE_NAME = NAME;
  F.SYMBOL = 'c_vsumN'; F.LANGUAGE = 'c'; F.CALLING = 'byval';
  F.VARIABLES = struct([]);
  F.VARIABLES(1).NAME = 'values'; F.VARIABLES(1).TYPE = 'double'; F.VARIABLES(1).MODE = 'input';  F.VARIABLES(1).VARIADIC = true;
  F.VARIABLES(2).NAME = 'result'; F.VARIABLES(2).TYPE = 'double'; F.VARIABLES(2).MODE = 'output'; F.VARIABLES(2).VARIADIC = false;
  ngen.gateway(F, created);

  try
    artifacts = ngen.build(created);
  catch ex
    if startsWith(ex.identifier, 'ngen:toolchainNotFound')
      rmdir(parent, 's');
      return % toolchain absent: skip cleanly
    end
    rethrow(ex);
  end
  assert_istrue(iscell(artifacts));
  gatewayLib = ngen_vfwd(artifacts{1});
  assert_istrue(isfile(gatewayLib));

  addmodule(created, NAME);
  loaded = true;
  % 0 trailing args -> 0; 1 arg -> itself; several -> their sum.
  assert_isequal(double(vbuild_sumN()), 0);
  assert_isequal(double(vbuild_sumN(5)), 5);
  assert_isequal(double(vbuild_sumN(1, 2, 3, 4)), 10);
  assert_isequal(double(vbuild_sumN(1.5, 2.5)), 4);

  removemodule(NAME);
  loaded = false;
  rmdir(parent, 's');
catch ex
  if loaded
    try
      removemodule(NAME);
    catch
    end
  end
  if isdir(parent)
    try
      rmdir(parent, 's');
    catch
    end
  end
  rethrow(ex);
end
%=============================================================================
function p = ngen_vfwd(p)
  p = strrep(p, '\', '/');
end
%=============================================================================
