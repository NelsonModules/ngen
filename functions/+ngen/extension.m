%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% result = ngen.extension(HEADERPATH, NAME, DESTINATION)
% result = ngen.extension(HEADERPATH, NAME, DESTINATION, 'Library', LIB, 'IncludeDir', INC)
% result = ngen.extension(..., 'Namespace', NS, 'Force', tf, 'DryRun', tf, 'Build', tf)
%   Capstone verb (roadmap Phase 4): wrap a whole third-party C library into a
%   complete Nelson builtin module by COMPOSING the other ngen verbs:
%
%     1. draft      = ngen.fromheader(HEADERPATH, 'Module', NAME, 'Namespace', NS)
%     2. moduleDir  = ngen.module(NAME, DESTINATION, 'Kind', 'builtin', ...)
%     3.              ngen.gateway(draft, moduleDir)
%     4.              wire the external library into the module build
%                     (writes moduleDir/external_libs.json, read by the
%                     generated builder.m and by ngen.build)
%     5. (Build)    ngen.build(moduleDir)
%
%   HEADERPATH   an existing C header describing the library's public functions.
%   NAME         the module name (a valid identifier); also the gateway name.
%   DESTINATION  an existing directory the module DESTINATION/NAME is created in.
%
%   Name-value options:
%     'Library'    (char | cellstr) path(s) to the external library to LINK. A
%                  static library is simplest: its symbols link straight into the
%                  builtin gateway shared library (no runtime DLL-path issue).
%     'IncludeDir' (char | cellstr) include dir(s) where HEADERPATH resolves.
%     'Namespace'  (char, default '') NELSON_NAMESPACE for every generated builtin.
%     'Force'      (logical, default false) overwrite DESTINATION/NAME if present.
%     'DryRun'     (logical, default false) write nothing; return the planned
%                  paths and the draft descriptors only.
%     'Build'      (logical, default false) run ngen.build at the end.
%     'Author'     (char, default '') when non-empty, add an "author" field to
%                  the generated module.json (passed through to ngen.module).
%     'License'    (char, default 'LGPL-3.0-or-later') SPDX license id written to
%                  module.json and the generated file-header SPDX lines.
%     'Description' (char, default the template text) the module.json description.
%     'Version'    (char, default '1.0.0') the module.json version.
%     'Typemap'    (struct | char) a user type-name -> ngen TYPE registry, passed
%                  through to ngen.fromheader (struct or JSON file path).
%     'Directives' (struct | char) the SWIG '.i' analog, passed through to
%                  ngen.fromheader to resolve DRAFT ambiguities declaratively
%                  (rename / ignore / mode / dimensions / typemap / calling /
%                  namespace / module), so a documented + directed header binds
%                  cleanly end to end.
%     'SmartTests' (logical, default false) forwarded to ngen.gateway: emit a
%                  RICH property-based test per bound builtin under
%                  DESTINATION/NAME/tests/test_<name>.m that, once the module is
%                  built and loaded, fuzzes valid in-domain inputs (no crash),
%                  asserts the output class/shape invariants and asserts
%                  determinism (same input -> isequaln).
%     'ObjectApi'  (logical | struct, default false) when true, after generating
%                  the flat builtins, DETECT the opaque-handle classes in the API
%                  (the 'Foo* create(); int use(Foo*); void free(Foo*)' pattern)
%                  and emit, per class T, an idiomatic 'classdef T < handle'
%                  facade in functions/@T/T.m: obj = T(args) calls the create
%                  builtin and stores the uint64 handle, obj.method(x) forwards to
%                  the flat builtin with the handle spliced in its native
%                  position, and delete/clear/scope-exit calls the destroy builtin
%                  (RAII auto-free, guarded against a double free). The flat
%                  builtins remain generated and callable (the facade is
%                  additive). Pass a STRUCT instead of true to steer detection:
%                  .role.<cfunc> forces a role ('ctor'/'method'/'dtor'/'flat'),
%                  .method.<cfunc> names a method, .class.<key> renames a class.
%
%   Returns a struct RESULT:
%     .module       the created module directory (or planned target on DryRun).
%     .descriptors  the DRAFT FUNCTIONS descriptor array from ngen.fromheader.
%     .todos        cellstr of the ambiguities the user MUST confirm (inferred
%                   MODE / TYPE / DIMENSION and stubbed prototypes). Empty for a
%                   clean header.
%     .warnings     alias of .todos (the fromheader ambiguity/stub summary).
%     .stubs        struct array of non-goal prototypes that were stubbed.
%     .header       the source header path.
%     .plannedPaths (DryRun only) the paths ngen.module WOULD create.
%     .externalLibsFile  the written external_libs.json (non-DryRun; '' when
%                   no Library / IncludeDir is given).
%     .todoFile     the written <NAME>.todo.md (non-DryRun).
%     .artifacts    (Build only) the built gateway library path(s).
%     .objectApi    true when the ObjectApi facade was requested.
%     .classes      (ObjectApi) per-class report structs: name, handle_type,
%                   constructors, methods (member -> builtin + handle position),
%                   destructor and hasDestructor. Empty when no class was formed.
%     .classdefFiles (ObjectApi, non-DryRun) the generated functions/@T/T.m paths.
%     .flatFunctions (ObjectApi) NELSON_NAMEs that stayed flat (no class).
%     .classification (ObjectApi) per-function role report {cfunc, role, class,
%                   member}.
%     .objectApiWarnings (ObjectApi) detection diagnostics (e.g. a class with no
%                   destructor, so no RAII auto-free).
%
%   IMPORTANT: the result is a DRAFT. Because a C header does not encode
%   input/output intent or array dimensions, ambiguous MODE / DIMENSION markers
%   in .todos (and <NAME>.todo.md) must be confirmed before the binding is
%   correct. For a clean header (unambiguous scalar prototypes) it is ready
%   as-is and .todos is empty.
function varargout = extension(HEADERPATH, NAME, DESTINATION, opts)
  arguments
    HEADERPATH {ngen_mustBeExistingFile}
    NAME {ngen_mustBeValidName}
    DESTINATION {ngen_mustBeExistingDirectory}
    opts.Library {ngen_mustBeTextOrCellstr} = {}
    opts.IncludeDir {ngen_mustBeTextOrCellstr} = {}
    opts.Namespace {ngen_mustBeOptionalName} = ''
    opts.Force (1,1) {mustBeNumericOrLogical} = false
    opts.DryRun (1,1) {mustBeNumericOrLogical} = false
    opts.Build (1,1) {mustBeNumericOrLogical} = false
    opts.Author {ngen_mustBeMetaText} = ''
    opts.License {ngen_mustBeSpdxLicense} = ''
    opts.Description {ngen_mustBeMetaText} = ''
    opts.Version {ngen_mustBeVersion} = ''
    opts.Typemap {ngen_mustBeTypemapSource} = []
    opts.Directives {ngen_mustBeDirectivesSource} = []
    opts.ObjectApi {ngen_mustBeObjectApiSpec} = false
    opts.SmartTests (1,1) {mustBeNumericOrLogical} = false
  end
  headerPath = char(HEADERPATH);
  name = char(NAME);
  destination = char(DESTINATION);
  namespace = char(opts.Namespace);
  force = logical(opts.Force);
  dryRun = logical(opts.DryRun);
  doBuild = logical(opts.Build);
  libs = ngen_as_cellstr(opts.Library);
  incs = ngen_as_cellstr(opts.IncludeDir);
  % Normalize the ObjectApi option: a logical/numeric scalar toggles the facade;
  % a struct enables it AND carries the detection overrides.
  if isstruct(opts.ObjectApi)
    objectApi = true;
    objectApiOverrides = opts.ObjectApi;
  else
    objectApi = logical(opts.ObjectApi);
    objectApiOverrides = struct();
  end
  % Prefilled-metadata options forwarded verbatim to ngen.module. Empty values
  % mean "unset" there (historical default kept), so the output is unchanged.
  metaArgs = {'Author', char(opts.Author), 'License', char(opts.License), ...
    'Description', char(opts.Description), 'Version', char(opts.Version)};

  % 1. DRAFT descriptors from the header (pure-.m parser; no toolchain). The user
  % typemap and directives thread through so a documented + directed header binds
  % cleanly end to end.
  [descriptors, report] = ngen.fromheader(headerPath, 'Module', name, 'Namespace', namespace, ...
    'Typemap', opts.Typemap, 'Directives', opts.Directives);

  result = struct();
  result.header = headerPath;
  result.descriptors = descriptors;
  result.todos = report.warnings;
  result.warnings = report.warnings;
  result.stubs = report.stubs;
  result.objectApi = objectApi;

  % 2. (DryRun) plan the module tree and stop: write nothing. When ObjectApi is
  % requested the classification is still reported (it needs only the descriptors
  % and the header), but no classdef file is written.
  if dryRun
    result.dryRun = true;
    result.module = ngen_fwd_slash([destination, '/', name]);
    result.plannedPaths = ngen.module(name, destination, 'Kind', 'builtin', ...
      'Force', force, 'DryRun', true, metaArgs{:});
    if objectApi
      det = ngen_detect_handle_classes(descriptors, {headerPath}, objectApiOverrides);
      result.classes = det.classInfos;
      result.flatFunctions = det.flatFunctions;
      result.classification = det.classification;
      result.objectApiWarnings = det.warnings;
      result.classdefFiles = {};
    end
    if nargout > 0
      varargout{1} = result;
    end
    return
  end

  % 2. Scaffold the builtin module.
  moduleDir = ngen_fwd_slash(ngen.module(name, destination, 'Kind', 'builtin', 'Force', force, metaArgs{:}));
  result.module = moduleDir;

  % 3. Fill builtin/ with the generated wrapper + gateway sources. When
  % SmartTests is requested, also emit a rich property-based test per builtin.
  ngen.gateway(descriptors, moduleDir, 'SmartTests', logical(opts.SmartTests));

  % 3b. (ObjectApi) detect the opaque-handle classes and emit an additive
  % 'classdef T < handle' RAII facade per class next to the flat builtins.
  if objectApi
    licenseId = char(opts.License);
    if isempty(licenseId)
      licenseId = 'LGPL-3.0-or-later';
    end
    det = ngen_detect_handle_classes(descriptors, {headerPath}, objectApiOverrides);
    result.flatFunctions = det.flatFunctions;
    result.classification = det.classification;
    result.objectApiWarnings = det.warnings;
    result.classdefFiles = {};
    classInfos = det.classInfos;
    for k = 1:numel(det.classes)
      cd = det.classes{k};
      classDir = [moduleDir, '/functions/@', cd.name];
      if ~isdir(classDir)
        mkdir(classDir);
      end
      classFile = [classDir, '/', cd.name, '.m'];
      emitOpts = struct();
      emitOpts.gen_comment = '% Generated by ngen.extension (ObjectApi).';
      emitOpts.wrap_comment = ['% Nelson classdef RAII handle wrapper for the C handle type ', cd.handle_type, '.'];
      emitOpts.prop_comment = '% opaque uint64 handle to the native C object';
      ngen_txt_to_file(ngen_classdef_emit(cd, licenseId, emitOpts), classFile);
      result.classdefFiles{end + 1} = ngen_fwd_slash(classFile);
      classInfos{k}.classdefFile = ngen_fwd_slash(classFile);
    end
    result.classes = classInfos;
    ngen_extension_print_objectapi(det, result.classdefFiles);
  end

  % 4. Wire the external library into the module build. builder.m and
  % ngen.build add the external_libs.json includes and libraries to the
  % Nelson SDK ones passed to dlgeneratemake.
  if isempty(libs) && isempty(incs)
    result.externalLibsFile = '';
  else
    result.externalLibsFile = ngen_write_external_libs(moduleDir, libs, incs);
  end

  % Draft-confirmation checklist inside the module.
  result.todoFile = ngen_write_extension_todo(moduleDir, name, headerPath, descriptors, report);

  % 5. (Build) compile the generated module against the Nelson SDK.
  if doBuild
    result.artifacts = ngen.build(moduleDir);
  end

  if nargout > 0
    varargout{1} = result;
  end
end
%=============================================================================
% Print the ObjectApi detection summary: the synthesized classes, their members,
% and what stayed flat.
function ngen_extension_print_objectapi(det, classdefFiles)
  fprintf('ngen.extension: ObjectApi detected %d handle class(es)\n', numel(det.classInfos));
  for k = 1:numel(det.classInfos)
    ci = det.classInfos{k};
    members = {};
    for j = 1:numel(ci.methods)
      members{end + 1} = ci.methods{j}.member;
    end
    if ci.hasDestructor
      raii = 'RAII auto-free';
    else
      raii = 'NO auto-free';
    end
    fprintf('  class %s (handle %s): %d ctor(s), method(s) [%s], %s\n', ...
      ci.name, ci.handle_type, numel(ci.constructors), strjoin(members, ', '), raii);
  end
  if ~isempty(det.flatFunctions)
    fprintf('  flat (not a class): %s\n', strjoin(det.flatFunctions, ', '));
  end
  for k = 1:numel(det.warnings)
    fprintf('  [warning] %s\n', det.warnings{k});
  end
  for k = 1:numel(classdefFiles)
    fprintf('  wrote %s\n', classdefFiles{k});
  end
end
%=============================================================================
