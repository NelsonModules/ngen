%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% result = ngen.fmu(FMUPATH)
% result = ngen.fmu(FMUPATH, 'Name', NAME, 'LibraryFile', FILE, ...)
%   Turn an FMU into a native nflow block by DELEGATING to Nelson's built-in FMU
%   import (module nflow_fmi): it validates the target, reads the model
%   description with fmiInfo and produces the block with fmuToBlock. ngen does
%   NOT parse or simulate FMI itself - all of that is Nelson's native, battle-
%   tested FMI path; this verb is the thin, validated ngen front for it, so an FMU
%   fits the same "point ngen at a target, get something usable" workflow as a C
%   header or a Rust crate.
%
%   FMUPATH is a path to a '.fmu' archive or an already-extracted FMU directory.
%
%   Options (the block-shaping ones are threaded straight to fmuToBlock):
%     'Name'        the block label / library title base (default: the FMU model
%                   identifier).
%     'LibraryFile' when given, also write a one-block library.json to this path
%                   (via fmuToBlock) and echo it in result.library.
%     'LibraryId'   the library id for that library.json (default 'user.<name>').
%     'IconDir'     directory to extract the FMU icon (model.png) into.
%     'ToBlock'     (logical, default true) also build the nflow block; when false
%                   only fmiInfo runs (inspect the FMU without forming a block).
%     'DryRun'      (logical, default false) validate the target shape and report
%                   the delegation plan; call neither fmiInfo nor fmuToBlock.
%
%   Returns a struct RESULT with fields:
%     .target     the resolved FMU path.
%     .info       the fmiInfo struct (empty on DryRun).
%     .block      the fmuToBlock block manifest struct (empty on DryRun or when
%                 'ToBlock' is false).
%     .library    the written library.json path ('LibraryFile'), else ''.
%     .valid      true when a well-formed 'fmu' block was produced.
%     .dryRun     true on a DryRun.
%     .summary    the printed "what you got / try it" lines (cellstr).
%     .tryIt      a one-line "try it" hint.
function varargout = fmu(FMUPATH, opts)
  arguments
    FMUPATH {ngen_mustBeTextScalar}
    opts.Name {ngen_mustBeMetaText} = ''
    opts.LibraryFile {ngen_mustBeTextScalar} = ''
    opts.LibraryId {ngen_mustBeMetaText} = ''
    opts.IconDir {ngen_mustBeTextScalar} = ''
    opts.ToBlock (1,1) {mustBeNumericOrLogical} = true
    opts.DryRun (1,1) {mustBeNumericOrLogical} = false
  end
  target = strtrim(char(FMUPATH));
  if isempty(target)
    error('ngen:invalidTargetNgenFmuFmupathNon', 'ngen.fmu: FMUPATH must be a non-empty .fmu file or extracted FMU directory.');
  end
  dryRun = logical(opts.DryRun);
  toBlock = logical(opts.ToBlock);

  % --- Shape validation (no delegation yet): a .fmu file or an FMU directory. --
  isDirTarget = isdir(target);
  [~, ~, ext] = fileparts(target);
  if ~isDirTarget && ~strcmpi(ext, '.fmu')
    error('ngen:unsupportedTargetNgenFmuTargetFmu', 'ngen.fmu: TARGET must be a .fmu file or an extracted FMU directory (got "%s").', target);
  end

  result = struct();
  result.target = ngen_fwd_slash(target);
  result.info = [];
  result.block = [];
  result.library = '';
  result.valid = false;
  result.dryRun = dryRun;
  result.summary = {};
  result.tryIt = '';

  if dryRun
    result.tryIt = sprintf('info = NFlow.fmi.info(''%s'')', result.target);
    result.summary = ngen_fmu_summary(result, toBlock);
    if nargout > 0
      varargout{1} = result;
    end
    return
  end

  % --- Delegation gate: the native FMU import module must be loaded. -----------
  if ~ismodule('nflow_fmi')
    error('ngen:moduleRequiredNgenFmuImportingFmu', 'ngen.fmu: importing an FMU requires the native FMU module "nflow_fmi", which is not loaded. Load it (it ships with Nelson) and retry.');
  end
  % --- Target must exist before we hand it to the native path. -----------------
  if ~isDirTarget && ~isfile(target)
    error('ngen:existingFileExpectedExistingFileExpected', 'an existing file expected.');
  end

  % --- Delegate: read the model description, then (optionally) form the block. -
  result.info = NFlow.fmi.info(target);
  if toBlock
    blockArgs = ngen_fmu_block_args(opts);
    result.block = NFlow.fmi.toBlock(target, blockArgs{:});
    result.valid = isstruct(result.block) && isfield(result.block, 'type') && ...
      strcmp(result.block.type, 'fmu');
    if ~isempty(char(opts.LibraryFile))
      result.library = ngen_fwd_slash(char(opts.LibraryFile));
    end
    result.tryIt = sprintf('block = NFlow.fmi.toBlock(''%s'')', result.target);
  else
    result.tryIt = sprintf('info = NFlow.fmi.info(''%s'')', result.target);
  end

  result.summary = ngen_fmu_summary(result, toBlock);
  if nargout > 0
    varargout{1} = result;
  end
end
%=============================================================================
% Assemble the name-value arguments threaded to fmuToBlock from the options that
% were actually supplied (an empty option is left at the fmuToBlock default).
function args = ngen_fmu_block_args(opts)
  args = {};
  if ~isempty(char(opts.Name))
    args{end + 1} = 'Name';
    args{end + 1} = char(opts.Name);
  end
  if ~isempty(char(opts.LibraryFile))
    args{end + 1} = 'LibraryFile';
    args{end + 1} = char(opts.LibraryFile);
  end
  if ~isempty(char(opts.LibraryId))
    args{end + 1} = 'LibraryId';
    args{end + 1} = char(opts.LibraryId);
  end
  if ~isempty(char(opts.IconDir))
    args{end + 1} = 'IconDir';
    args{end + 1} = char(opts.IconDir);
  end
end
%=============================================================================
% Print (and return) a concise "what you got / try it" summary.
function lines = ngen_fmu_summary(result, toBlock)
  lines = {};
  if result.dryRun
    lines{end + 1} = sprintf('ngen.fmu: [DryRun] would import the FMU via nflow_fmi (fmiInfo%s).', ...
      ngen_fmu_iff(toBlock, ' + fmuToBlock', ''));
    lines{end + 1} = sprintf('  target: %s', result.target);
  else
    lines{end + 1} = 'ngen.fmu: FMU imported via Nelson native FMU support (nflow_fmi).';
    lines{end + 1} = sprintf('  target: %s', result.target);
    if ~isempty(result.info) && isstruct(result.info) && isfield(result.info, 'fmiVersion')
      lines{end + 1} = sprintf('  FMI version: %s', char(result.info.fmiVersion));
    end
    if result.valid
      nIn = ngen_fmu_count(result.block, 'inputs');
      nOut = ngen_fmu_count(result.block, 'outputs');
      lines{end + 1} = sprintf('  nflow block "%s": %d input(s), %d output(s).', ...
        char(result.block.label), nIn, nOut);
    end
    if ~isempty(result.library)
      lines{end + 1} = sprintf('  library.json: %s', result.library);
    end
  end
  if ~isempty(result.tryIt)
    lines{end + 1} = sprintf('  try it: %s', result.tryIt);
  end
  for k = 1:numel(lines)
    fprintf('%s\n', lines{k});
  end
end
%=============================================================================
function n = ngen_fmu_count(block, field)
  n = 0;
  if isstruct(block) && isfield(block, field)
    n = numel(block.(field));
  end
end
%=============================================================================
function s = ngen_fmu_iff(cond, a, b)
  if cond
    s = a;
  else
    s = b;
  end
end
%=============================================================================
