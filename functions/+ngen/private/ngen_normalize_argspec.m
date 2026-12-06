%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% spec = ngen_normalize_argspec(A)
%   Validate and normalize the 'Arguments' specification passed to ngen.addmacro
%   into a homogeneous struct array with fields NAME, SIZE, TYPE, VALIDATORS,
%   DEFAULT and HASDEFAULT. A is a struct array with a required NAME field and
%   optional SIZE (a '(m,n)' text or a numeric [m n] vector), TYPE (a Nelson
%   class name), VALIDATORS (a cellstr of validator function names) and DEFAULT
%   (a text expression). Raises ngen:invalidArguments on a malformed
%   entry, so the generated .m surface always carries a well-formed arguments
%   block. Once a parameter carries a DEFAULT, every following parameter must
%   also carry one (the arguments-block rule for optional positional inputs).
%
%   An optional logical NAMEVALUE field marks an entry as a NAME-VALUE option
%   ('opts.NAME' in the generated arguments block, collected into a trailing
%   'opts' parameter) instead of a positional input. Every name-value option must
%   follow every positional input (the positional / name-value ordering rule of
%   an arguments block). The normalized spec carries the flag as NAMEVALUE.
function spec = ngen_normalize_argspec(A)
  if ~isstruct(A) || isempty(A)
    error('ngen:invalidArgumentsArgumentsNonEmptyStruct', 'Arguments must be a non-empty struct array with a NAME field.');
  end
  if ~isfield(A, 'NAME')
    error('ngen:invalidArgumentsArgumentsStructHaveName', 'Arguments struct must have a NAME field.');
  end
  spec = struct('NAME', {}, 'SIZE', {}, 'TYPE', {}, 'VALIDATORS', {}, 'DEFAULT', {}, 'HASDEFAULT', {}, 'NAMEVALUE', {});
  seenDefault = false;
  seenNameValue = false;
  usedNames = {};
  for k = 1:numel(A)
    e = A(k);
    name = char(e.NAME);
    if isempty(regexp(name, '^[A-Za-z_][A-Za-z0-9_]*$', 'once'))
      error('ngen:invalidArgumentsEachArgumentsNameValid', 'Each Arguments NAME must be a valid identifier.');
    end
    if any(strcmp(usedNames, name))
      error('ngen:invalidArgumentsDuplicateArgumentsName', 'Duplicate Arguments NAME.');
    end
    usedNames{end + 1} = name;
    s = struct();
    s.NAME = name;
    s.SIZE = ngen_argspec_size(e);
    s.TYPE = ngen_argspec_text(e, 'TYPE');
    s.VALIDATORS = ngen_argspec_validators(e);
    [s.DEFAULT, s.HASDEFAULT] = ngen_argspec_default(e);
    s.NAMEVALUE = ngen_argspec_namevalue(e);
    if s.NAMEVALUE
      % A name-value option must follow every positional input (the arguments
      % block groups them into a trailing 'opts' parameter).
      seenNameValue = true;
    else
      if seenNameValue
        error('ngen:invalidArgumentsPositionalArgumentsEntryCannot', 'A positional Arguments entry cannot follow a name-value one.');
      end
      % The default-ordering rule applies only to positional inputs.
      if s.HASDEFAULT
        seenDefault = true;
      elseif seenDefault
        error('ngen:invalidArgumentsRequiredArgumentsEntryCannot', 'A required Arguments entry cannot follow one with a DEFAULT.');
      end
    end
    spec(end + 1) = s;
  end
end
%=============================================================================
% The NAMEVALUE flag of an entry (default false). Marks the entry a name-value
% option ('opts.NAME') rather than a positional input.
function tf = ngen_argspec_namevalue(e)
  tf = false;
  if isfield(e, 'NAMEVALUE') && ~isempty(e.NAMEVALUE)
    tf = logical(e.NAMEVALUE);
  end
end
%=============================================================================
% The SIZE clause text, or '' when absent. A numeric [m n] vector is formatted
% as '(m,n)' (a non-finite entry becomes ':'); a text value is used verbatim.
function s = ngen_argspec_size(e)
  s = '';
  if ~isfield(e, 'SIZE') || isempty(e.SIZE)
    return
  end
  v = e.SIZE;
  if isnumeric(v)
    parts = cell(1, numel(v));
    for k = 1:numel(v)
      if isfinite(v(k))
        parts{k} = int2str(v(k));
      else
        parts{k} = ':';
      end
    end
    s = ['(', strjoin(parts, ','), ')'];
  else
    s = char(v);
  end
end
%=============================================================================
% A named optional text field, or '' when absent / empty.
function s = ngen_argspec_text(e, field)
  s = '';
  if isfield(e, field) && ~isempty(e.(field))
    s = char(e.(field));
  end
end
%=============================================================================
% The VALIDATORS cellstr, or {} when absent. Accepts a single char (one
% validator) or a cellstr (several).
function v = ngen_argspec_validators(e)
  v = {};
  if ~isfield(e, 'VALIDATORS') || isempty(e.VALIDATORS)
    return
  end
  raw = e.VALIDATORS;
  if ischar(raw)
    v = {raw};
  elseif iscell(raw)
    v = cell(1, numel(raw));
    for k = 1:numel(raw)
      v{k} = char(raw{k});
    end
  else
    error('ngen:invalidArgumentsValidatorsCharCellstr', 'VALIDATORS must be a char or a cellstr.');
  end
end
%=============================================================================
% The DEFAULT expression text and a HASDEFAULT flag. A field that is absent
% yields no default (a required parameter). An explicit empty text ('' / "")
% still counts as a supplied default value.
function [d, has] = ngen_argspec_default(e)
  d = '';
  has = false;
  if isfield(e, 'DEFAULT') && ngen_argspec_has_field_value(e, 'DEFAULT')
    d = char(string(e.DEFAULT));
    has = true;
  end
end
%=============================================================================
% True when a struct field is present with a real (non-[]) value. An explicit
% empty text is a value; a [] placeholder (an unset field grown into the array)
% is not.
function tf = ngen_argspec_has_field_value(e, field)
  tf = false;
  if ~isfield(e, field)
    return
  end
  v = e.(field);
  if isnumeric(v) && isempty(v)
    return
  end
  tf = true;
end
%=============================================================================
