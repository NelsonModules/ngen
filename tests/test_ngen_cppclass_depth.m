%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Depth coverage for ngen.cppclass beyond the single-signature MVP, at the
% PARSE -> descriptor -> shim -> classdef level (NO build):
%   (1) OVERLOADED methods / constructors - distinct numeric-suffixed shim
%       builtins; the classdef dispatches on argument count and, for a same-arity
%       overload, on the argument class.
%   (2) SINGLE public non-virtual INHERITANCE - the base's public methods bound
%       on the derived wrapper (called through the derived pointer); multiple
%       inheritance rejected with a reason.
%   (3) BOUNDED STL - std::string and std::vector<double> as method parameters
%       and returns (const char* / const T*+length parameters, an opaque handle
%       plus ngen_stl_* accessor builtins for a return).
%
% The end-to-end build+drive proof is test_ngen_cppclass_depth_build.m. Gated on
% clang.cindex: skips cleanly when the libclang binding cannot be provisioned.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
NAME = 'ccdepth';
parent = strrep([tempdir(), 'ngen_ccd_', createGUID()], '\', '/');
try
  mkdir(parent);
  ext = [parent, '/ext'];
  mkdir(ext);
  filewrite([ext, '/poly.hpp'], ngen_depth_header());
  dest = [parent, '/dest'];
  mkdir(dest);

  try
    r = ngen.cppclass([ext, '/poly.hpp'], NAME, dest);
  catch ex
    if startsWith(ex.identifier, 'ngen:clangRequired')
      rmdir(parent, 's');
      return % clang.cindex cannot be provisioned: skip cleanly
    end
    rethrow(ex);
  end

  classNames = cellfun(@(c) c.name, r.classes, 'UniformOutput', false);
  poly = r.classes{find(strcmp(classNames, 'Poly'), 1)};
  multi = r.classes{find(strcmp(classNames, 'Multi'), 1)};

  % (1) Overloads: two constructors (Poly() / Poly(int)) and three 'area'
  %     overloads, each a distinct numeric-suffixed shim builtin.
  builtinNames = {r.descriptors.NELSON_NAME};
  assert_istrue(any(strcmp(builtinNames, 'Poly_new_1')));
  assert_istrue(any(strcmp(builtinNames, 'Poly_new_2')));
  assert_istrue(any(strcmp(builtinNames, 'Poly_area_1')));
  assert_istrue(any(strcmp(builtinNames, 'Poly_area_2')));
  assert_istrue(any(strcmp(builtinNames, 'Poly_area_3')));

  % The generated classdef dispatches the overloaded 'area' on argument count
  % and the same-arity overload on the argument class.
  cls = fileread(r.classdefFiles{find(strcmp(classNames, 'Poly'), 1)});
  assert_istrue(contains(cls, 'function varargout = area(obj, varargin)'));
  assert_istrue(contains(cls, 'switch numel(varargin)'));
  assert_istrue(contains(cls, 'isa(varargin{1}, ''int32'')'));
  assert_istrue(contains(cls, 'isa(varargin{1}, ''double'')'));

  % (2) Inheritance: 'sides' from the base Shape is bound on Poly (inherited),
  %     alongside Poly's own members.
  polyMembers = {poly.methods.member};
  assert_istrue(any(strcmp(polyMembers, 'sides')));
  assert_istrue(any(strcmp(polyMembers, 'area')));
  assert_isequal(poly.bases, {'Shape'});
  inheritedFlags = [poly.methods.inherited];
  sidesIdx = find(strcmp(polyMembers, 'sides'), 1);
  assert_istrue(logical(inheritedFlags(sidesIdx)));
  % The shim calls the inherited method through the DERIVED pointer.
  shim = fileread(r.shimFile);
  assert_istrue(contains(shim, 'int Poly_sides(void* self)'));
  assert_istrue(contains(shim, 'static_cast<Poly*>(self)->sides()'));

  % Multiple inheritance is rejected; Multi still binds its own method.
  multiReasons = {multi.skipped.reason};
  assert_istrue(any(cellfun(@(s) ~isempty(strfind(s, 'multiple inheritance')), multiReasons)));
  assert_istrue(any(strcmp({multi.methods.member}, 'own')));

  % (3) STL: setName / name / sum / scale are BOUND (not skipped).
  assert_istrue(any(strcmp(polyMembers, 'setName')));
  assert_istrue(any(strcmp(polyMembers, 'name')));
  assert_istrue(any(strcmp(polyMembers, 'sum')));
  assert_istrue(any(strcmp(polyMembers, 'scale')));
  % std::string parameter -> const char*; std::vector -> const double* + length.
  assert_istrue(contains(shim, 'void Poly_setName(void* self, const char* n)'));
  assert_istrue(contains(shim, 'std::string(n)'));
  assert_istrue(contains(shim, 'double Poly_sum(void* self, const double* v, int64_t v_len)'));
  assert_istrue(contains(shim, 'std::vector<double>(v, v + v_len)'));
  % std::string / std::vector returns -> opaque handle + accessor builtins.
  assert_istrue(contains(shim, 'void* Poly_name(void* self)'));
  assert_istrue(contains(shim, 'new std::string('));
  assert_istrue(contains(shim, 'void* Poly_scale('));
  assert_istrue(contains(shim, 'new std::vector<double>('));
  assert_istrue(any(strcmp(builtinNames, 'ngen_stl_string_size')));
  assert_istrue(any(strcmp(builtinNames, 'ngen_stl_string_get')));
  assert_istrue(any(strcmp(builtinNames, 'ngen_stl_string_free')));
  assert_istrue(any(strcmp(builtinNames, 'ngen_stl_vec_double_size')));
  % The classdef reads an STL return through the accessor sequence.
  assert_istrue(contains(cls, 'stl_h_ = Poly_name(obj.handle_'));
  assert_istrue(contains(cls, 'result = char(stl_v_);'));
  assert_istrue(contains(cls, 'Poly_sum(obj.handle_, varargin{1}, numel(varargin{1}))'));

  rmdir(parent, 's');
catch ex
  if isdir(parent)
    try
      rmdir(parent, 's');
    catch
    end
  end
  rethrow(ex);
end
%=============================================================================
% The fixture header: a base class, a derived class with overloaded ctors and an
% overloaded method plus STL parameter/return methods, and a multiply-inheriting
% class (its inheritance must be rejected).
function decls = ngen_depth_header()
  decls = { ...
    '#include <string>', ...
    '#include <vector>', ...
    'class Shape {', ...
    'public:', ...
    '  Shape();', ...
    '  int sides();', ...
    '  ~Shape();', ...
    '};', ...
    'class Mixin {', ...
    'public:', ...
    '  Mixin();', ...
    '  int extra();', ...
    '  ~Mixin();', ...
    '};', ...
    'class Poly : public Shape {', ...
    '  std::string nm_;', ...
    'public:', ...
    '  Poly();', ...
    '  Poly(int n);', ...
    '  int area();', ...
    '  int area(int m);', ...
    '  double area(double m);', ...
    '  void setName(const std::string& n);', ...
    '  std::string name();', ...
    '  double sum(const std::vector<double>& v);', ...
    '  std::vector<double> scale(const std::vector<double>& v, double f);', ...
    '  ~Poly();', ...
    '};', ...
    'class Multi : public Shape, public Mixin {', ...
    'public:', ...
    '  Multi();', ...
    '  int own();', ...
    '  ~Multi();', ...
    '};' };
end
%=============================================================================
