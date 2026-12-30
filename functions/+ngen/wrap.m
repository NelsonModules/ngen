%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% result = ngen.wrap(TARGET)
% result = ngen.wrap(TARGET, 'Name', NAME, 'Dest', DIR, 'Library', LIB, ...)
%   The flagship one-command verb: point ngen at a TARGET and get back a working,
%   loaded Nelson module. ngen.wrap DETECTS what the target is (a C header, a C++
%   class header, a flat C handle API, an FMU or a directory holding one) and
%   ROUTES to the right specialized verb, then builds it, loads it, validates it
%   with ngen.doctor, prints a friendly "what you got / try it" summary and,
%   optionally, packages and publishes it - all in a single call.
%
%   TARGET may be:
%     - a '.h' C header           -> ngen.extension (a full builtin module). When
%                                    a create / use / free opaque-handle API is
%                                    detected, 'ObjectApi' is auto-enabled so the
%                                    module also gets a 'classdef T < handle'
%                                    facade (unless 'ObjectApi', false).
%     - a '.hpp'/'.hxx'/'.h' with
%       C++ classes               -> ngen.cppclass (C++ classes -> classdef).
%     - a '.fmu' file             -> DELEGATED to Nelson's native FMU import
%                                    (module nflow_fmi): NFlow.fmi.info(TARGET) and, with
%                                    'ToBlock', NFlow.fmi.toBlock(TARGET). Nothing is
%                                    rebuilt.
%     - a directory               -> the first header ('*.h' then '*.hpp'/'*.hxx')
%                                    and, if present, a sibling library are found
%                                    and wrapped as above.
%
%   Name-value options:
%     'Name'        (char) the module name; default derived from the target
%                   basename (sanitized to a valid identifier).
%     'Dest'        (char) an existing directory the module is created in; default
%                   tempdir().
%     'Library'     (char | cellstr) the native library to link (see ngen.extension
%                   / ngen.cppclass).
%     'IncludeDir'  (char | cellstr) extra include dir(s).
%     'Namespace'   (char, default '') NELSON_NAMESPACE for the generated builtins.
%     'Language'    (char) 'auto' (default), 'c' or 'cpp' to force the route for a
%                   '.h' header.
%     'ObjectApi'   (logical, default auto) force the classdef handle facade on/off
%                   for a C header; auto enables it when a handle API is detected.
%     'Blocks'      (logical, default false) also run ngen.cblocks to emit the
%                   scalar C functions as draggable nflow blocks (C targets).
%     'SmartTests'  (logical, default true) emit rich property-based tests.
%     'Build'       (logical, default true) compile with ngen.build and load the
%                   module so it is immediately usable.
%     'ToBlock'     (logical, default false) for an FMU target, also build the
%                   nflow block with fmuToBlock.
%     'Publish'     (logical, default false) package the built module into a '.nmz'
%                   with nmm('package', ...) and publish it into the LOCAL registry
%                   with nmm('publish', ...). Set NELSON_NMM_REGISTRY before the
%                   call to target a specific registry.json.
%     'PublishDryRun' (logical, default false) publish with '-dry-run' (compute the
%                   registry entry, write nothing to the registry).
%     'Force'       (logical, default false) overwrite Dest/Name if present.
%     'DryRun'      (logical, default false) plan only; write nothing, build
%                   nothing, and never touch the toolchain, the loader or nmm.
%     'Detect'      (logical, default false) return the detection result only
%                   (.kind, .header, .library, .target) without routing - the
%                   fastest, most dependency-free way to ask "what is this?".
%     'Author' / 'License' / 'Description' / 'Version'  module.json metadata,
%                   threaded to the composed verb.
%     'Class'       (char | cellstr) for a C++ target, bind only these class(es).
%
%   Returns a struct RESULT with fields:
%     .kind       'c' | 'cpp' | 'fmu' (the detected route).
%     .target     the resolved target path.
%     .header     the wrapped header (empty for an FMU).
%     .module     the created module directory (or planned target on DryRun).
%     .descriptors the bound FUNCTIONS descriptors (C / C++ routes).
%     .classes    the per-class report structs (ObjectApi / C++ routes).
%     .blocks     the nflow block types created ('Blocks' option).
%     .todos      the fromheader confirmation TODOs (C route).
%     .artifacts  the built library path(s) ('Build').
%     .doctor     the ngen.doctor report of the generated module.
%     .info       the fmiInfo struct (FMU route).
%     .block      the fmuToBlock struct (FMU route + 'ToBlock').
%     .package    the produced '.nmz' path ('Publish').
%     .publish    the nmm publish result / dry-run report ('Publish').
%     .summary    the printed "what you got" lines (cellstr).
%     .tryIt      a one-line "try it" hint.
%     .dryRun     true on a DryRun.
function varargout = wrap(TARGET, opts)
  arguments
    TARGET {ngen_mustBeTextScalar}
    opts.Name {ngen_mustBeOptionalName} = ''
    opts.Dest {ngen_mustBeTextScalar} = ''
    opts.Library {ngen_mustBeTextOrCellstr} = {}
    opts.IncludeDir {ngen_mustBeTextOrCellstr} = {}
    opts.Namespace {ngen_mustBeOptionalName} = ''
    opts.Language {ngen_mustBeWrapLanguage} = 'auto'
    opts.ObjectApi {ngen_mustBeOptionalLogical} = []
    opts.Blocks (1,1) {mustBeNumericOrLogical} = false
    opts.SmartTests (1,1) {mustBeNumericOrLogical} = true
    opts.Build (1,1) {mustBeNumericOrLogical} = true
    opts.ToBlock (1,1) {mustBeNumericOrLogical} = false
    opts.Publish (1,1) {mustBeNumericOrLogical} = false
    opts.PublishDryRun (1,1) {mustBeNumericOrLogical} = false
    opts.Force (1,1) {mustBeNumericOrLogical} = false
    opts.DryRun (1,1) {mustBeNumericOrLogical} = false
    opts.Detect (1,1) {mustBeNumericOrLogical} = false
    opts.Author {ngen_mustBeMetaText} = ''
    opts.License {ngen_mustBeSpdxLicense} = ''
    opts.Description {ngen_mustBeMetaText} = ''
    opts.Version {ngen_mustBeVersion} = ''
    opts.Class {ngen_mustBeTextOrCellstr} = {}
  end
  target = char(TARGET);
  if isempty(target)
    error('ngen:invalidTargetNgenWrapTargetNon', 'ngen.wrap: TARGET must be a non-empty file or directory path.');
  end
  dryRun = logical(opts.DryRun);

  % --- 1. DETECT the target kind and resolve the header / library. -----------
  detection = ngen_wrap_detect_kind(target, char(opts.Language));

  result = ngen_wrap_empty_result();
  result.kind = detection.kind;
  result.target = detection.target;
  result.header = detection.header;
  result.dryRun = dryRun;

  % Detection-only short-circuit: answer "what is this?" with no dependency.
  if logical(opts.Detect)
    result.library = detection.library;
    if nargout > 0
      varargout{1} = result;
    end
    return
  end

  % Merge the library discovered inside a directory target with any explicit one.
  libs = ngen_wrap_merge_libs(detection.library, ngen_as_cellstr(opts.Library));
  incs = ngen_as_cellstr(opts.IncludeDir);
  name = ngen_wrap_resolve_name(char(opts.Name), detection);
  dest = ngen_wrap_resolve_dest(char(opts.Dest));
  namespace = char(opts.Namespace);
  force = logical(opts.Force);
  doBuild = logical(opts.Build) && ~dryRun;
  metaArgs = {'Author', char(opts.Author), 'License', char(opts.License), ...
    'Description', char(opts.Description), 'Version', char(opts.Version)};

  % --- 2. ROUTE. -------------------------------------------------------------
  switch detection.kind
    case 'fmu'
      result = ngen_wrap_route_fmu(result, detection, logical(opts.ToBlock), dryRun);
    case 'cpp'
      result = ngen_wrap_route_cpp(result, detection, name, dest, libs, incs, ...
        namespace, force, doBuild, dryRun, ngen_as_cellstr(opts.Class), metaArgs);
    case 'c'
      result = ngen_wrap_route_c(result, detection, name, dest, libs, incs, ...
        namespace, force, doBuild, dryRun, logical(opts.SmartTests), opts.ObjectApi, ...
        logical(opts.Blocks), metaArgs);
    otherwise
      error('ngen:unsupportedTargetNgenWrapUnsupportedTarget2', 'ngen.wrap: unsupported target kind "%s".', detection.kind);
  end

  % --- 3. LOAD + doctor (built module routes only). --------------------------
  if ~dryRun && ~strcmp(detection.kind, 'fmu') && ~isempty(result.module) && isdir(result.module)
    result.doctor = ngen.doctor(result.module);
    if doBuild
      result = ngen_wrap_load_module(result, name);
    end
  end

  % --- 4. PUBLISH (optional). ------------------------------------------------
  if ~dryRun && logical(opts.Publish) && ~strcmp(detection.kind, 'fmu')
    result = ngen_wrap_publish(result, name, dest, logical(opts.PublishDryRun));
  end

  % --- 5. Friendly "what you got / try it" summary. --------------------------
  result = ngen_wrap_summary(result, name);

  if nargout > 0
    varargout{1} = result;
  end
end
%=============================================================================
% A fully-populated, empty RESULT so every documented field always exists.
function result = ngen_wrap_empty_result()
  result = struct();
  result.kind = '';
  result.target = '';
  result.header = '';
  result.module = '';
  result.descriptors = [];
  result.classes = {};
  result.blocks = {};
  result.todos = {};
  result.artifacts = {};
  result.doctor = [];
  result.info = [];
  result.block = [];
  result.package = '';
  result.publish = [];
  result.loaded = false;
  result.library = {};
  result.summary = {};
  result.tryIt = '';
  result.dryRun = false;
end
%=============================================================================
% FMU route: DELEGATE to Nelson's native FMU import (module nflow_fmi). Never
% rebuild any FMU machinery.
function result = ngen_wrap_route_fmu(result, detection, toBlock, dryRun)
  result.kind = 'fmu';
  result.header = '';
  if dryRun
    % Plan only: no fmiInfo call, no module. Report the delegation target.
    return
  end
  if ~ismodule('nflow_fmi')
    error('ngen:moduleRequiredNgenWrapWrappingFmu', 'ngen.wrap: wrapping an FMU requires the native FMU import module "nflow_fmi", which is not loaded. Load it (it ships with Nelson) and retry.');
  end
  if ~isfile(detection.target)
    error('ngen:existingFileExpectedExistingFileExpected', 'an existing file expected.');
  end
  result.info = NFlow.fmi.info(detection.target);
  if toBlock
    result.block = NFlow.fmi.toBlock(detection.target);
  end
end
%=============================================================================
% C++ route: bind the class(es) with ngen.cppclass (needs clang). On DryRun the
% detection stands even without a toolchain: the plan is returned and the class
% descriptors are filled only when clang is available.
function result = ngen_wrap_route_cpp(result, detection, name, dest, libs, incs, ...
    namespace, force, doBuild, dryRun, classFilter, metaArgs)
  result.kind = 'cpp';
  header = detection.header;
  if dryRun
    result.module = ngen_fwd_slash([dest, '/', name]);
    try
      r = ngen.cppclass(header, name, dest, 'Library', libs, 'IncludeDir', incs, ...
        'Namespace', namespace, 'Class', classFilter, 'Force', force, 'DryRun', true, metaArgs{:});
      result.descriptors = r.descriptors;
      result.classes = r.classes;
    catch
      % Toolchain absent: keep the routing decision; the plan is best-effort.
      result.descriptors = [];
      result.classes = {};
    end
    return
  end
  r = ngen.cppclass(header, name, dest, 'Library', libs, 'IncludeDir', incs, ...
    'Namespace', namespace, 'Class', classFilter, 'Force', force, 'Build', doBuild, metaArgs{:});
  result.module = r.module;
  result.descriptors = r.descriptors;
  result.classes = r.classes;
  if isfield(r, 'artifacts')
    result.artifacts = r.artifacts;
  end
end
%=============================================================================
% C route: bind the whole C library with ngen.extension. ObjectApi is
% auto-enabled when a create / use / free handle API is detected (unless the
% caller forced it on/off). With 'Blocks', the scalar C functions ALSO become
% draggable nflow blocks via ngen.cblocks.
function result = ngen_wrap_route_c(result, detection, name, dest, libs, incs, ...
    namespace, force, doBuild, dryRun, smartTests, objectApiOpt, doBlocks, metaArgs)
  result.kind = 'c';
  header = detection.header;

  % Draft descriptors up front, so ObjectApi can be auto-decided and the todos
  % reported even on a DryRun.
  [descriptors, report] = ngen.fromheader(header, 'Module', name, 'Namespace', namespace);
  result.descriptors = descriptors;
  result.todos = report.warnings;

  objectApi = ngen_wrap_decide_objectapi(objectApiOpt, descriptors, header);

  extArgs = {'Library', libs, 'IncludeDir', incs, 'Namespace', namespace, ...
    'ObjectApi', objectApi, 'SmartTests', smartTests, 'Force', force, metaArgs{:}};

  if dryRun
    r = ngen.extension(header, name, dest, extArgs{:}, 'DryRun', true);
    result.module = r.module;
    if isfield(r, 'classes')
      result.classes = r.classes;
    end
    return
  end

  r = ngen.extension(header, name, dest, extArgs{:}, 'Build', doBuild);
  result.module = r.module;
  if isfield(r, 'classes')
    result.classes = r.classes;
  end
  if isfield(r, 'artifacts')
    result.artifacts = r.artifacts;
  end

  % Optional: also emit the scalar C functions as nflow blocks.
  if doBlocks
    result = ngen_wrap_emit_blocks(result, header, name, dest, libs, incs, ...
      namespace, force, doBuild, metaArgs);
  end
end
%=============================================================================
% Decide whether to enable the ObjectApi classdef facade: honor an explicit
% on/off, otherwise auto-enable when the handle-class detector forms a class.
function objectApi = ngen_wrap_decide_objectapi(objectApiOpt, descriptors, header)
  if ~isempty(objectApiOpt)
    objectApi = logical(objectApiOpt);
    return
  end
  det = ngen_detect_handle_classes(descriptors, {header}, struct());
  objectApi = ~isempty(det.classes);
end
%=============================================================================
% Also turn the scalar C functions into draggable nflow blocks. Failures here
% are non-fatal advisories: the builtin module is the primary deliverable.
function result = ngen_wrap_emit_blocks(result, header, name, dest, libs, incs, ...
    namespace, force, doBuild, metaArgs)
  blocksName = [name, '_blocks'];
  try
    rb = ngen.cblocks(header, blocksName, dest, 'Library', libs, 'IncludeDir', incs, ...
      'Namespace', namespace, 'Force', force, 'Build', doBuild, metaArgs{:});
    result.blocks = rb.blocks;
    result.blocksLibrary = rb.library;
  catch ex
    fprintf('ngen.wrap: [warning] could not emit nflow blocks: %s\n', ex.message);
  end
end
%=============================================================================
% Load the freshly built module so it is immediately usable. A re-run replaces a
% same-named module already loaded.
function result = ngen_wrap_load_module(result, name)
  if isempty(result.artifacts)
    return
  end
  try
    if ismodule(name)
      removemodule(name);
    end
    addmodule(result.module, name);
    result.loaded = true;
  catch ex
    fprintf('ngen.wrap: [warning] built the module but could not load it: %s\n', ex.message);
    result.loaded = false;
  end
end
%=============================================================================
% Publish flow: register the built module with nmm (creating its lock file),
% package it into a '.nmz', then publish it into the LOCAL registry. nmm reads
% NELSON_NMM_REGISTRY at call time, so set it BEFORE calling ngen.wrap.
function result = ngen_wrap_publish(result, name, dest, publishDryRun)
  if isempty(result.module) || ~isdir(result.module)
    error('ngen:nothingToPublish', 'ngen.wrap: nothing to publish (no built module). Publish requires Build (the default).');
  end
  % nmm can only package an INSTALLED module (it needs the module-lock.json nmm
  % writes on install), and it only recognizes a local module directory that has
  % a builder.m. Provide the builder.m, then install from the local directory
  % (skipping the re-run of its tests).
  ngen_wrap_ensure_builder(result.module, name);
  % Free the addmodule-loaded instance so nmm can install and load its own copy
  % under the same name without a conflict.
  if ismodule(name)
    try
      removemodule(name);
    catch
    end
    result.loaded = false;
  end
  if ~ngen_wrap_nmm_knows(name)
    nmm('install', result.module, '-no-tests');
    result.loaded = ismodule(name);
  end
  result.package = nmm('package', name, dest);
  if publishDryRun
    result.publish = nmm('publish', result.package, '-dry-run');
  else
    result.publish = nmm('publish', result.package);
  end
end
%=============================================================================
% True when nmm's installed-module list already knows NAME.
function tf = ngen_wrap_nmm_knows(name)
  tf = false;
  try
    lst = nmm('list');
    tf = isstruct(lst) && isfield(lst, name);
  catch
    tf = false;
  end
end
%=============================================================================
% Merge a directory-discovered library with any explicit 'Library' entries,
% dropping duplicates and preserving order (explicit first).
function libs = ngen_wrap_merge_libs(discovered, explicit)
  libs = {};
  for k = 1:numel(explicit)
    libs{end + 1} = ngen_fwd_slash(explicit{k}); %#ok<AGROW>
  end
  for k = 1:numel(discovered)
    d = ngen_fwd_slash(discovered{k});
    if ~any(strcmp(libs, d))
      libs{end + 1} = d; %#ok<AGROW>
    end
  end
end
%=============================================================================
% Resolve the module NAME: an explicit valid name wins; otherwise derive one
% from the target basename, sanitized to a valid identifier.
function name = ngen_wrap_resolve_name(explicit, detection)
  if ~isempty(explicit)
    name = explicit;
    return
  end
  if strcmp(detection.kind, 'fmu')
    base = detection.target;
  else
    base = detection.header;
  end
  [~, stem, ~] = fileparts(char(base));
  name = ngen_wrap_sanitize_name(stem);
end
%=============================================================================
% Turn an arbitrary basename into a valid Nelson identifier.
function name = ngen_wrap_sanitize_name(stem)
  name = regexprep(char(stem), '[^A-Za-z0-9_]', '_');
  if isempty(name) || isempty(regexp(name(1), '[A-Za-z_]', 'once'))
    name = ['m_', name];
  end
end
%=============================================================================
% Resolve the destination: an explicit existing directory wins; default is
% tempdir(). A non-existent explicit directory is a clear error.
function dest = ngen_wrap_resolve_dest(explicit)
  if isempty(explicit)
    dest = ngen_fwd_slash(tempdir());
    return
  end
  if ~isdir(explicit)
    error('ngen:existingDirectoryExpected', 'an existing directory expected.');
  end
  dest = ngen_fwd_slash(explicit);
end
%=============================================================================
% Print (and return) a concise "what you got" summary and a one-line "try it"
% hint so a newcomer sees success at a glance.
function result = ngen_wrap_summary(result, name)
  lines = {};
  switch result.kind
    case 'fmu'
      lines{end + 1} = sprintf('ngen.wrap: FMU imported via Nelson native FMU support (nflow_fmi).');
      if ~isempty(result.info) && isstruct(result.info)
        lines{end + 1} = sprintf('  target: %s', result.target);
        result.tryIt = sprintf('info = NFlow.fmi.info(''%s'')', result.target);
      end
      if ~isempty(result.block)
        lines{end + 1} = '  nflow block created with fmuToBlock.';
        result.tryIt = sprintf('block = NFlow.fmi.toBlock(''%s'')', result.target);
      end
    case {'c', 'cpp'}
      nFun = numel(result.descriptors);
      nClass = numel(result.classes);
      nBlk = numel(result.blocks);
      if result.dryRun
        head = sprintf('ngen.wrap: [DryRun] planned %s module "%s"', upper(result.kind), name);
      else
        head = sprintf('ngen.wrap: module "%s" ready', name);
      end
      lines{end + 1} = head;
      lines{end + 1} = sprintf('  kind: %s   bound functions: %d   classes: %d   blocks: %d', ...
        result.kind, nFun, nClass, nBlk);
      if ~isempty(result.module)
        lines{end + 1} = sprintf('  module: %s', result.module);
      end
      if ~isempty(result.todos)
        lines{end + 1} = sprintf('  TODO: %d confirmation(s) to review (see result.todos).', numel(result.todos));
      end
      if ~result.dryRun && result.loaded
        lines{end + 1} = '  loaded and ready to call.';
      end
      if ~isempty(result.doctor) && isstruct(result.doctor)
        if result.doctor.ok
          lines{end + 1} = '  doctor: ok.';
        else
          lines{end + 1} = sprintf('  doctor: %d issue(s).', numel(result.doctor.errors));
        end
      end
      if ~isempty(result.package)
        lines{end + 1} = sprintf('  package: %s', result.package);
      end
      result.tryIt = ngen_wrap_tryit_hint(result);
    otherwise
      % nothing
  end
  if ~isempty(result.tryIt)
    lines{end + 1} = sprintf('  try it: %s', result.tryIt);
  end
  for k = 1:numel(lines)
    fprintf('%s\n', lines{k});
  end
  result.summary = lines;
end
%=============================================================================
% Build a one-line "try it" hint: an object constructor when a class was formed,
% otherwise the first bound function's call form.
function hint = ngen_wrap_tryit_hint(result)
  hint = '';
  if ~isempty(result.classes)
    cls = result.classes{1};
    if isstruct(cls) && isfield(cls, 'name')
      hint = sprintf('obj = %s(...)', cls.name);
      return
    end
  end
  if ~isempty(result.descriptors)
    d = result.descriptors(1);
    argNames = {};
    if isfield(d, 'VARIABLES')
      for k = 1:numel(d.VARIABLES)
        v = d.VARIABLES(k);
        if isfield(v, 'MODE') && any(strcmp(v.MODE, {'input', 'in_out'}))
          argNames{end + 1} = v.NAME; %#ok<AGROW>
        end
      end
    end
    hint = sprintf('y = %s(%s)', d.NELSON_NAME, strjoin(argNames, ', '));
  end
end
%=============================================================================
