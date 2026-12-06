%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% result = ngen.cppclass(HEADERPATH, MODULE, DESTINATION)
% result = ngen.cppclass(HEADERPATH, MODULE, DESTINATION, 'Library', LIB, 'IncludeDir', INC)
% result = ngen.cppclass(..., 'Class', NAMES, 'Force', tf, 'DryRun', tf, 'Build', tf)
%   Bind the C++ class(es) declared in HEADERPATH into a Nelson builtin module by
%   COMPOSING the ngen verbs, the SWIG-level "wrap a C++ class as a Nelson
%   classdef" capability:
%
%     1. preflight  clang.cindex (REQUIRED; auto-provisions the libclang wheel)
%     2. parse      the header with clang -> public classes, constructors, scalar
%                   methods, destructor
%     3. shim       generate an extern "C" .cpp: <Class>_new / <Class>_<method> /
%                   <Class>_delete calling new / method / delete
%     4. module     ngen.module(MODULE, DESTINATION, 'Kind', 'builtin')
%     5. gateway    ngen.gateway of the shim functions (self = opaque uint64
%                   handle, scalar args/return)
%     6. classdef   generate functions/@<Class>/<Class>.m: obj = Class(args);
%                   y = obj.method(x); delete on clear
%     7. (Build)    ngen.build(moduleDir)
%
%   HEADERPATH   an existing C++ header declaring one or more classes.
%   MODULE       the module name (a valid identifier); also the gateway name.
%   DESTINATION  an existing directory the module DESTINATION/MODULE is created in.
%
%   Name-value options:
%     'Library'    (char | cellstr) path(s) to the compiled library providing the
%                  class implementation (a static library is simplest). Omit for a
%                  header-only class (methods defined inline in the header).
%     'IncludeDir' (char | cellstr) extra include dir(s); the header's own
%                  directory is always added.
%     'Class'      (char | cellstr) bind only these class name(s); default all.
%     'Namespace'  (char, default '') NELSON_NAMESPACE for the generated builtins.
%     'Force'      (logical, default false) overwrite DESTINATION/MODULE if present.
%     'DryRun'     (logical, default false) write nothing; return the plan, the
%                  class descriptors and the gateway descriptors only.
%     'Build'      (logical, default false) run ngen.build at the end.
%     'AutoInstall'(logical, default true) let the preflight run
%                  'pip install libclang' when clang.cindex is missing.
%     'Author' / 'License' / 'Description' / 'Version'  prefilled module.json
%                  metadata, passed through to ngen.module.
%
%   Returns a struct RESULT with fields module, header, classes (the per-class
%   descriptors: bound constructors/methods, skipped members and why, destructor),
%   descriptors (the gateway FUNCTIONS), shimFile, classdefFiles, externalLibsFile,
%   preflight (the clang preflight messages) and, with 'Build', artifacts.
%
%   MVP scope. Bound: a single (or several independent) class(es) with scalar
%   by-value constructor/method parameters and a scalar or void return, a public
%   destructor, and simple namespace qualification; overloaded ctors/methods are
%   disambiguated by argument count. DEFERRED (skipped with a reason, documented):
%   templates, general overload resolution, inheritance / virtual base methods,
%   operator overloading, exceptions-as-Nelson-errors (only a basic catch),
%   std::string / STL / by-value class params/returns, and static methods.
function varargout = cppclass(HEADERPATH, MODULE, DESTINATION, opts)
  arguments
    HEADERPATH {ngen_mustBeExistingFile}
    MODULE {ngen_mustBeValidName}
    DESTINATION {ngen_mustBeExistingDirectory}
    opts.Library {ngen_mustBeTextOrCellstr} = {}
    opts.IncludeDir {ngen_mustBeTextOrCellstr} = {}
    opts.Class {ngen_mustBeTextOrCellstr} = {}
    opts.Namespace {ngen_mustBeOptionalName} = ''
    opts.Force (1,1) {mustBeNumericOrLogical} = false
    opts.DryRun (1,1) {mustBeNumericOrLogical} = false
    opts.Build (1,1) {mustBeNumericOrLogical} = false
    opts.AutoInstall (1,1) {mustBeNumericOrLogical} = true
    opts.Author {ngen_mustBeMetaText} = ''
    opts.License {ngen_mustBeSpdxLicense} = ''
    opts.Description {ngen_mustBeMetaText} = ''
    opts.Version {ngen_mustBeVersion} = ''
  end
  headerPath = ngen_fwd_slash(char(HEADERPATH));
  name = char(MODULE);
  destination = char(DESTINATION);
  namespace = char(opts.Namespace);
  force = logical(opts.Force);
  dryRun = logical(opts.DryRun);
  doBuild = logical(opts.Build);
  libs = ngen_as_cellstr(opts.Library);
  incs = ngen_as_cellstr(opts.IncludeDir);
  classFilter = ngen_as_cellstr(opts.Class);
  metaArgs = {'Author', char(opts.Author), 'License', char(opts.License), ...
    'Description', char(opts.Description), 'Version', char(opts.Version)};

  % The header's own directory is always on the include path (for the shim
  % #include and for clang's parse of any sibling headers).
  headerDir = ngen_fwd_slash(fileparts(headerPath));
  [~, headerBase, headerExt] = fileparts(headerPath);
  headerInclude = [headerBase, headerExt];
  parseIncs = [{headerDir}, incs(:)'];

  % --- 1. Preflight clang.cindex (REQUIRED). --------------------------------
  pf = ngen_clang_preflight(logical(opts.AutoInstall));
  for k = 1:numel(pf.messages)
    fprintf('ngen.cppclass: %s\n', pf.messages{k});
  end
  if ~pf.ok
    error('ngen:clangRequired', 'ngen.cppclass requires clang.cindex (the libclang python binding), which could not be provisioned. Configure a Python (pyenv) and install the ''libclang'' wheel, then retry.');
  end

  % --- 2. Parse the header with clang. --------------------------------------
  [classes, ok, msg] = ngen_parse_cpp_header(headerPath, parseIncs);
  if ~ok
    error('ngen:cppParseFailed', 'ngen.cppclass could not parse the header: %s', msg);
  end
  classes = ngen_filter_classes(classes, classFilter);
  if isempty(classes)
    error('ngen:noClassFound', 'ngen.cppclass found no bindable class in %s.', headerPath);
  end

  % --- 3. Per-class descriptors + gateway functions + shim specs. -----------
  classDescs = {};
  gatewayFns = ngen_empty_gateway();
  shimSpecs = ngen_empty_shim();
  for k = 1:numel(classes)
    [cd, gf, ss] = ngen_cppclass_descriptors(classes(k), name, namespace);
    classDescs{end + 1} = cd;
    for j = 1:numel(gf)
      gatewayFns(end + 1) = gf(j);
    end
    for j = 1:numel(ss)
      shimSpecs(end + 1) = ss(j);
    end
  end

  % --- STL container return accessors. A std::string / std::vector return is
  %     read back through module-wide ngen_stl_* builtins (opaque handle -> size
  %     -> element copy -> free); generate them once for the whole module. ------
  [accGateways, accShimLines] = ngen_cppclass_stl_accessors(shimSpecs, name, namespace);
  for j = 1:numel(accGateways)
    gatewayFns(end + 1) = accGateways(j);
  end

  result = struct();
  result.header = headerPath;
  result.classes = classDescs;
  result.descriptors = gatewayFns;
  result.preflight = pf.messages;
  result.headerInclude = headerInclude;

  ngen_cppclass_print_summary(headerPath, classDescs, gatewayFns);

  % --- (DryRun) plan only: write nothing. -----------------------------------
  if dryRun
    result.dryRun = true;
    result.module = ngen_fwd_slash([destination, '/', name]);
    result.plannedPaths = ngen.module(name, destination, 'Kind', 'builtin', ...
      'Force', force, 'DryRun', true, metaArgs{:});
    if nargout > 0
      varargout{1} = result;
    end
    return
  end

  if isempty(gatewayFns)
    error('ngen:noBindableMember', 'ngen.cppclass bound no constructor, method or destructor (every member had an unsupported signature).');
  end

  % --- 4. Scaffold the builtin module. --------------------------------------
  moduleDir = ngen_fwd_slash(ngen.module(name, destination, 'Kind', 'builtin', 'Force', force, metaArgs{:}));
  result.module = moduleDir;

  % --- 5. Generate the wrapper + gateway sources for the shim functions. ----
  ngen.gateway(gatewayFns, moduleDir);

  % --- 3b. Write the extern "C" shim .cpp next to the generated sources so the
  %     module build (every builtin/cpp/*.cpp) compiles it together. ----------
  shimTxt = ngen_cppclass_shim(headerInclude, shimSpecs, accShimLines);
  result.shimFile = [moduleDir, '/builtin/cpp/', name, '_cppclass_shim.cpp'];
  ngen_txt_to_file(shimTxt, result.shimFile);

  % --- 6. Generate the classdef handle wrapper per class. -------------------
  licenseId = char(opts.License);
  if isempty(licenseId)
    licenseId = 'LGPL-3.0-or-later';
  end
  result.classdefFiles = {};
  for k = 1:numel(classDescs)
    cd = classDescs{k};
    classDir = [moduleDir, '/functions/@', cd.name];
    if ~isdir(classDir)
      mkdir(classDir);
    end
    classFile = [classDir, '/', cd.name, '.m'];
    ngen_txt_to_file(ngen_cppclass_classdef(cd, licenseId), classFile);
    result.classdefFiles{end + 1} = classFile;
  end

  % --- 6b. Wire the header include dir + the implementation library into the
  %     module build (external_libs.json, read by builder.m and ngen.build).
  allIncs = [{headerDir}, incs(:)'];
  result.externalLibsFile = ngen_write_external_libs(moduleDir, libs, allIncs);

  % --- 7. (Build) compile the generated module. -----------------------------
  if doBuild
    result.artifacts = ngen.build(moduleDir);
  end

  if nargout > 0
    varargout{1} = result;
  end
end
%=============================================================================
% Keep only the classes whose name is in FILTER (a cellstr). An empty filter
% keeps all classes.
function out = ngen_filter_classes(classes, filter)
  if isempty(filter)
    out = classes;
    return
  end
  out = classes([]);
  for k = 1:numel(classes)
    if any(strcmp(filter, classes(k).name))
      out(end + 1) = classes(k);
    end
  end
end
%=============================================================================
function ngen_cppclass_print_summary(headerPath, classDescs, gatewayFns)
  fprintf('ngen.cppclass: %d class(es) bound from %s\n', numel(classDescs), headerPath);
  for k = 1:numel(classDescs)
    cd = classDescs{k};
    nCtor = numel(cd.constructors);
    nMeth = numel(cd.methods);
    nSkip = numel(cd.skipped);
    nInher = 0;
    if isfield(cd, 'methods') && ~isempty(cd.methods) && isfield(cd.methods, 'inherited')
      nInher = sum([cd.methods.inherited]);
    end
    if isfield(cd, 'bases') && ~isempty(cd.bases)
      fprintf('  class %s (: %s): %d constructor(s), %d method(s) bound (%d inherited), %d member(s) skipped\n', ...
        cd.name, strjoin(cd.bases, ', '), nCtor, nMeth, nInher, nSkip);
    else
      fprintf('  class %s: %d constructor(s), %d method(s) bound, %d member(s) skipped\n', ...
        cd.name, nCtor, nMeth, nSkip);
    end
    for j = 1:nSkip
      fprintf('    [skip] %s  -- %s\n', cd.skipped(j).signature, cd.skipped(j).reason);
    end
  end
  fprintf('  %d shim builtin(s) generated.\n', numel(gatewayFns));
end
%=============================================================================
function a = ngen_empty_gateway()
  a = struct('NELSON_NAME', {}, 'NELSON_NAMESPACE', {}, 'MODULE_NAME', {}, ...
    'SYMBOL', {}, 'LANGUAGE', {}, 'CALLING', {}, 'VARIABLES', {});
end
%=============================================================================
function a = ngen_empty_shim()
  a = struct('builtin', {}, 'kind', {}, 'cpp_class', {}, 'cpp_member', {}, ...
    'params', {}, 'ret_ngen', {}, 'ret_cpp', {}, 'const_method', {}, 'ret_stl', {});
end
%=============================================================================
