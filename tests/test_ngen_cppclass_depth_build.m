%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% End-to-end proof that ngen.cppclass binds the DEPTH features into a real,
% compiled C++ class and drives them from Nelson:
%   (1) an OVERLOADED method resolved by argument count and by argument class;
%   (2) a SINGLE public non-virtual BASE method called on the derived object;
%   (3) BOUNDED STL - a std::string and a std::vector<double> round-tripped as
%       both method parameters and returns.
%
% Author a base + derived C++ class, compile it to a STATIC library, bind and
% build the module, then construct and drive it. Gated on toolchain + clang:
% skips cleanly when cmake is absent, when ngen.cppclass raises
% ngen:clangRequired, or when ngen.build raises
% ngen:toolchainNotFound.
%=============================================================================
if ~ismodule('ngen'), addpath([fileparts(mfilename('fullpathext')), '/../functions']); end
%=============================================================================
NAME = 'ccdbmod';
parent = strrep([tempdir(), 'ngen_ccdb_', createGUID()], '\', '/');
loaded = false;

cmakeExe = ngen_ccd_cmake();
if isempty(cmakeExe)
  return % no cmake: skip cleanly
end

try
  mkdir(parent);
  ext = [parent, '/ext'];
  mkdir(ext);
  filewrite([ext, '/poly.hpp'], ngen_depth_header());
  filewrite([ext, '/poly.cpp'], ngen_depth_impl());
  filewrite([ext, '/CMakeLists.txt'], { ...
    'cmake_minimum_required(VERSION 3.16)', ...
    'project(poly CXX)', ...
    'set(CMAKE_CXX_STANDARD 17)', ...
    'add_library(poly STATIC poly.cpp)' });

  extBuild = [ext, '/build'];
  cfg = ['"', cmakeExe, '" -S "', ext, '" -B "', extBuild, '"'];
  if ispc()
    cfg = [cfg, ' -A x64'];
  end
  [s1, ~] = system(cfg);
  if s1 ~= 0
    rmdir(parent, 's');
    return % cannot configure the fixture library: skip
  end
  [s2, ~] = system(['"', cmakeExe, '" --build "', extBuild, '" --config Release']);
  if s2 ~= 0
    rmdir(parent, 's');
    return % cannot build the fixture library: skip
  end
  staticLib = ngen_ccd_lib(extBuild);
  if isempty(staticLib)
    rmdir(parent, 's');
    return % fixture static library not produced: skip
  end

  dest = [parent, '/d'];
  mkdir(dest);
  try
    r = ngen.cppclass([ext, '/poly.hpp'], NAME, dest, 'Library', staticLib, 'Build', true);
  catch ex
    if startsWith(ex.identifier, 'ngen:clangRequired') || ...
        startsWith(ex.identifier, 'ngen:toolchainNotFound')
      rmdir(parent, 's');
      return % clang or Nelson SDK absent: skip cleanly
    end
    rethrow(ex);
  end

  addmodule(r.module, NAME);
  loaded = true;

  p = Poly(int32(3));
  assert_isequal(class(p), 'Poly');

  % (1) overloaded method 'area': by arity and by argument class.
  assert_isequal(double(p.area()), 100);
  assert_isequal(double(p.area(int32(4))), 40);
  assert_isequal(p.area(2.5), 3.0);

  % (2) inherited base method through the derived object.
  assert_isequal(double(p.sides()), 7);

  % (3) STL round-trips: string parameter + return, vector parameter, vector
  %     parameter + return.
  p.setName('hex');
  assert_isequal(p.name(), 'hex!');
  assert_isequal(p.sum([1 2 3 4]), 10);
  assert_isequal(p.scale([1 2 3], 2.5), [2.5 5 7.5]);

  delete(p);
  clear p;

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
function src = ngen_depth_impl()
  src = { ...
    '#include "poly.hpp"', ...
    'Shape::Shape() {}', ...
    'int Shape::sides() { return 7; }', ...
    'Shape::~Shape() {}', ...
    'Mixin::Mixin() {}', ...
    'int Mixin::extra() { return 1; }', ...
    'Mixin::~Mixin() {}', ...
    'Poly::Poly() {}', ...
    'Poly::Poly(int n) : nm_("n") { (void)n; }', ...
    'int Poly::area() { return 100; }', ...
    'int Poly::area(int m) { return m * 10; }', ...
    'double Poly::area(double m) { return m + 0.5; }', ...
    'void Poly::setName(const std::string& n) { nm_ = n; }', ...
    'std::string Poly::name() { return nm_ + "!"; }', ...
    'double Poly::sum(const std::vector<double>& v) { double s = 0; for (double x : v) s += x; return s; }', ...
    'std::vector<double> Poly::scale(const std::vector<double>& v, double f) { std::vector<double> o; for (double x : v) o.push_back(x * f); return o; }', ...
    'Poly::~Poly() {}', ...
    'Multi::Multi() {}', ...
    'int Multi::own() { return 42; }', ...
    'Multi::~Multi() {}' };
end
%=============================================================================
function exe = ngen_ccd_cmake()
  exe = '';
  [st, ~] = system('cmake --version');
  if st == 0
    exe = 'cmake';
    return
  end
  cand = 'C:/Program Files/CMake/bin/cmake.exe';
  if isfile(cand)
    exe = cand;
  end
end
%=============================================================================
function lib = ngen_ccd_lib(buildDir)
  buildDir = strrep(buildDir, '\', '/');
  candidates = { ...
    [buildDir, '/Release/poly.lib'], ...
    [buildDir, '/poly.lib'], ...
    [buildDir, '/libpoly.a'], ...
    [buildDir, '/Release/libpoly.a'] };
  lib = '';
  for k = 1:numel(candidates)
    if isfile(candidates{k})
      lib = candidates{k};
      return
    end
  end
end
%=============================================================================
