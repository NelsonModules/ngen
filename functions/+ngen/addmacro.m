%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% created = ngen.addmacro(MODULEDIR, FUNCNAME)
%   Add a new .m function skeleton named FUNCNAME to the EXISTING generated
%   module rooted at MODULEDIR. The file is written under the module's
%   functions/ directory, respecting a package layout: when the module uses a
%   single functions/+PKG package (a package named after the module is
%   preferred), the function joins that package; otherwise it is written flat
%   under functions/.
%
%   MODULEDIR must be an existing directory that contains a functions/
%   subdirectory. FUNCNAME must be a valid identifier and must not already
%   exist as a function of the module (else ngen:targetAlreadyExists).
%
%   'Arguments' (a struct array, default []): OPT-IN typed input validation. When
%   supplied, the generated function takes the named parameters and opens with a
%   modern 'arguments ... end' block derived from the spec instead of the plain
%   varargin stub. Each entry has a required NAME and optional SIZE (a '(m,n)'
%   text or a numeric [m n] vector), TYPE (a Nelson class name), VALIDATORS (a
%   validator name or a cellstr of them) and DEFAULT (a text expression that
%   makes the parameter optional). An optional logical NAMEVALUE field marks an
%   entry a NAME-VALUE option ('opts.NAME', collected into a trailing 'opts'
%   parameter); every name-value option must follow every positional input.
%   Omitting 'Arguments' leaves the historical stub output byte-identical.
%
%   Returns the created file path as an optional output.
function varargout = addmacro(NGEN_MODULEDIR, NGEN_FUNCNAME, opts)
  arguments
    NGEN_MODULEDIR {ngen_mustBeExistingDirectory}
    NGEN_FUNCNAME {ngen_mustBeValidName}
    opts.Arguments = []
  end
  moduleDir = ngen_fwd_slash(char(NGEN_MODULEDIR));
  funcName = char(NGEN_FUNCNAME);
  functionsDir = [moduleDir, '/functions'];
  if ~isdir(functionsDir)
    error('ngen:notAModule', 'MODULEDIR has no functions/ directory (not a module).');
  end
  targetDir = ngen_macro_package_dir(moduleDir, functionsDir);
  target = [targetDir, '/', funcName, '.m'];
  if isfile(target)
    error('ngen:targetAlreadyExistsFunctionNameAlreadyExists', 'a function with this name already exists (will not overwrite).');
  end
  % The generated file-header SPDX line defaults to the configured License when
  % the user has set one (ngen.config('set', 'License', ...)); when unset it
  % stays 'LGPL-3.0-or-later', so the output is byte-identical to before.
  license = ngen_config_default('License', 'LGPL-3.0-or-later');
  if isempty(opts.Arguments)
    % Default: the plain stub template (byte-identical historical output).
    templateDir = [ngen_module_root(), '/templates/macro_function'];
    ngen_render_template(templateDir, targetDir, {'@NGEN_NAME@', '@NGEN_LICENSE@'}, {funcName, license});
  else
    % Opt-in: a typed stub carrying a generated arguments block.
    spec = ngen_normalize_argspec(opts.Arguments);
    if ~isdir(targetDir)
      mkdir(targetDir);
    end
    ngen_txt_to_file(ngen_macro_function_with_arguments(funcName, spec, license), target);
  end
  if nargout > 0
    varargout{1} = target;
  end
end
%=============================================================================
