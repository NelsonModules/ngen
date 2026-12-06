%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% result = ngen_scaffold(NAME, DESTINATION, TEMPLATE)
% result = ngen_scaffold(NAME, DESTINATION, TEMPLATE, FORCE, DRYRUN)
%   Shared implementation behind ngen.module and ngen.blocklib. Validates NAME
%   as a C/identifier, checks that DESTINATION is an existing directory, and
%   renders the embedded template TEMPLATE into DESTINATION/NAME.
%
%   FORCE (default false): when the target already exists, remove and regenerate
%   it instead of raising ngen:targetAlreadyExists.
%   DRYRUN (default false): write nothing; return a cellstr of the paths that
%   WOULD be created (computed from the template tree and destination).
%
%   Returns the created path (char) normally, or the planned-paths cellstr when
%   DRYRUN is true.
%
%   NGEN_USERTEMPLATEDIR (optional): when non-empty and it contains a subtree
%   matching NGEN_TEMPLATE, that user template is rendered instead of the
%   embedded one (see ngen_resolve_template_dir); empty keeps the embedded
%   default so behavior is unchanged.
%
%   NGEN_META (optional): a struct of prefilled-metadata options (fields Author /
%   License / Description / Version, each empty for "unset"). It feeds the
%   @NGEN_VERSION@ / @NGEN_LICENSE@ / @NGEN_DESCRIPTION@ / @NGEN_AUTHOR_FIELD@
%   render tokens (see ngen_metadata_tokens). Omitted or all-default keeps the
%   generated output byte-identical to previous ngen versions.
function result = ngen_scaffold(NGEN_NAME, NGEN_DESTINATION, NGEN_TEMPLATE, NGEN_FORCE, NGEN_DRYRUN, NGEN_USERTEMPLATEDIR, NGEN_META)
  if nargin < 4 || isempty(NGEN_FORCE)
    NGEN_FORCE = false;
  end
  if nargin < 5 || isempty(NGEN_DRYRUN)
    NGEN_DRYRUN = false;
  end
  if nargin < 6 || isempty(NGEN_USERTEMPLATEDIR)
    NGEN_USERTEMPLATEDIR = '';
  end
  if nargin < 7 || isempty(NGEN_META)
    NGEN_META = ngen_metadata_defaults();
  end
  NGEN_FORCE = logical(NGEN_FORCE);
  NGEN_DRYRUN = logical(NGEN_DRYRUN);
  if ~(ischar(NGEN_NAME) || isStringScalar(NGEN_NAME))
    error('ngen:invalidNameNameCharacterVector', 'NAME must be a character vector.');
  end
  NGEN_NAME = char(NGEN_NAME);
  if isempty(regexp(NGEN_NAME, '^[A-Za-z_][A-Za-z0-9_]*$', 'once'))
    error('ngen:invalidNameNameValidIdentifierZa', 'NAME must be a valid identifier ([A-Za-z_][A-Za-z0-9_]*).');
  end
  if ~(ischar(NGEN_DESTINATION) || isStringScalar(NGEN_DESTINATION))
    error('ngen:existingDirectoryExpected', 'an existing directory expected.');
  end
  NGEN_DESTINATION = char(NGEN_DESTINATION);
  if ~isdir(NGEN_DESTINATION)
    error('ngen:existingDirectoryExpected', 'an existing directory expected.');
  end
  target = [NGEN_DESTINATION, '/', NGEN_NAME];
  % Opt-in localization: seed the register/unregister blocks (via render tokens)
  % and the empty en_US locale stubs. Off by default -> both tokens expand to ''
  % and no stub is written, so the generated tree stays byte-identical.
  i18nEnabled = isfield(NGEN_META, 'I18n') && logical(NGEN_META.I18n);
  templateDir = ngen_resolve_template_dir(NGEN_TEMPLATE, char(NGEN_USERTEMPLATEDIR));
  if NGEN_DRYRUN
    result = ngen_plan_template_paths(templateDir, target, {'@NGEN_NAME@'}, {NGEN_NAME});
    if i18nEnabled
      result = [result(:); ngen_i18n_seed_stubs(target, NGEN_NAME, true)'];
    end
    return
  end
  if isdir(target) || isfile(target)
    if NGEN_FORCE
      if isdir(target)
        rmdir(target, 's');
      else
        delete(target);
      end
    else
      error('ngen:targetAlreadyExistsTargetAlreadyExistsWill', 'target already exists (will not overwrite).');
    end
  end
  mkdir(target);
  [metaNames, metaValues] = ngen_metadata_tokens(NGEN_META, NGEN_TEMPLATE);
  [i18nNames, i18nValues] = ngen_i18n_scaffold_tokens(NGEN_NAME, i18nEnabled);
  tokenNames = [{'@NGEN_NAME@'}, metaNames, i18nNames];
  tokenValues = [{NGEN_NAME}, metaValues, i18nValues];
  ngen_render_template(templateDir, target, tokenNames, tokenValues);
  if i18nEnabled
    ngen_i18n_seed_stubs(target, NGEN_NAME);
  end
  result = target;
end
%=============================================================================
