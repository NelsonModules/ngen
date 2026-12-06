%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% created = ngen.blocklib(NAME, DESTINATION)
% created = ngen.blocklib(NAME, DESTINATION, 'Force', true)
% planned = ngen.blocklib(NAME, DESTINATION, 'DryRun', true)
% created = ngen.blocklib(NAME, DESTINATION, 'Blocks', SPEC)
%   Scaffold an nflow block plugin library named NAME under the existing
%   directory DESTINATION. This is NOT a classic Nelson module (no module.json
%   / loader.m): it is a shared-library plugin loaded at runtime by nflow via
%   the C ABI declared in BlockPlugin.h.
%   'Force' (default false): overwrite DESTINATION/NAME when it already exists
%           (remove + regenerate) instead of raising targetAlreadyExists.
%   'DryRun' (default false): write nothing; return a cellstr of the paths that
%           WOULD be created.
%   'Blocks' (default []): a specification of MULTIPLE blocks. SPEC is either a
%           struct array (one element per block) or a character vector / string
%           naming a JSON file that holds an array of block specs. Each block
%           spec supports the fields: type (required identifier), label,
%           inputs / outputs (a port count or a port list), params (a struct
%           mapping parameter name -> default value), phases (cellstr, default
%           {'ALGEBRAIC'}), and an optional formula (a scalar expression over
%           in0,in1,..., parameter names, dt and t) that drives the generated
%           simulation handler and the C/Rust codegen templates. A block with a
%           'state' field ({name, init}) is generated as a stateful accumulator.
%           When 'Blocks' is omitted the library keeps today's single sample
%           Gain block (unchanged default).
%   'Author' (default ''): when non-empty, add an "author" field to library.json.
%   'License' (default 'LGPL-3.0-or-later'): SPDX license id written to
%           library.json and the generated file-header SPDX lines.
%   'Description' (default the template text): the library.json "comment".
%   'Version' (default '1.0.0'): the library.json "version".
%   Returns the created path DESTINATION/NAME (or, with DryRun, the planned
%   paths cellstr) as an optional output.
function varargout = blocklib(NGEN_NAME, NGEN_DESTINATION, opts)
  arguments
    NGEN_NAME {ngen_mustBeValidName}
    NGEN_DESTINATION {ngen_mustBeExistingDirectory}
    opts.Force (1,1) {mustBeNumericOrLogical} = false
    opts.DryRun (1,1) {mustBeNumericOrLogical} = false
    opts.TemplateDir {ngen_mustBeOptionalTemplateDir} = ''
    opts.Blocks {ngen_mustBeBlockSpec} = []
    opts.Author {ngen_mustBeMetaText} = ''
    opts.License {ngen_mustBeSpdxLicense} = ''
    opts.Description {ngen_mustBeMetaText} = ''
    opts.Version {ngen_mustBeVersion} = ''
  end
  meta = ngen_meta_from_opts(opts);
  if isempty(opts.Blocks)
    % Unchanged default: render the embedded single-Gain nflow template.
    result = ngen_scaffold(NGEN_NAME, NGEN_DESTINATION, 'nflow', opts.Force, opts.DryRun, opts.TemplateDir, meta);
    if nargout > 0
      varargout{1} = result;
    end
    return
  end
  % Multi-block / formula path: parse and normalize the specification first so
  % that an invalid spec is reported before anything is written.
  specs = ngen_parse_block_specs(opts.Blocks);
  target = [char(NGEN_DESTINATION), '/', char(NGEN_NAME)];
  if opts.DryRun
    plan = ngen_scaffold(NGEN_NAME, NGEN_DESTINATION, 'nflow', opts.Force, true, opts.TemplateDir);
    plan = ngen_blocklib_plan_extra(plan, target, specs);
    if nargout > 0
      varargout{1} = plan;
    end
    return
  end
  % Scaffold the shared base tree (CMakeLists.txt, README.md, ...) from the
  % embedded template, then overwrite library.json / <NAME>.cpp / blocks.js and
  % add icons/ from the parsed specification.
  target = ngen_scaffold(NGEN_NAME, NGEN_DESTINATION, 'nflow', opts.Force, false, opts.TemplateDir, meta);
  ngen_generate_blocklib(char(NGEN_NAME), target, specs, meta);
  if nargout > 0
    varargout{1} = target;
  end
end
%=============================================================================
function plan = ngen_blocklib_plan_extra(plan, target, specs)
  target = ngen_fwd_slash(target);
  plan{end + 1} = [target, '/icons'];
  for k = 1:numel(specs)
    plan{end + 1} = [target, '/icons/', specs(k).type, '.svg'];
  end
end
%=============================================================================
