%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% info = ngen_formula_codegen(FORMULA, INPUTCOUNT, PARAMS, STATENAME)
%   Validate a block FORMULA (a scalar expression) and translate it into the
%   two forms the generator needs:
%     .handlerExpr    the expression for the C++ simulation handler, where
%                     inputs (in0,in1,...), parameters, dt/t and the optional
%                     accumulator STATENAME are plain local variables.
%     .stepExpr       the same expression with the placeholder syntax used by
%                     nflow codegen templates: inK -> {inK}, a parameter "p"
%                     with default D -> {param:p:D}, dt/t -> {dt}/{t}, and the
%                     accumulator -> {state:STATENAME}.
%     .hasCalls       true when the formula calls a math function (Rust codegen
%                     for math functions is out of scope, so it is skipped).
%
%   Only a realistic subset is accepted: arithmetic over the declared inputs,
%   parameters, dt, t and (for a stateful accumulator) the state name, plus a
%   whitelist of scalar math functions. Any other identifier, or a character
%   outside [A-Za-z0-9_ .,+-*/()], raises ngen:invalidFormula so the
%   library never emits non-compiling C++.
%
%   PARAMS is the normalized struct array (.name/.default); STATENAME is '' for
%   an algebraic block.
function info = ngen_formula_codegen(formula, inputCount, params, stateName)
  formula = char(formula);
  if isempty(regexp(formula, '^[A-Za-z0-9_ \t\.,\+\-\*/\(\)]*$', 'once'))
    error('ngen:invalidFormulaFormulaSContainsUnsupported', 'formula "%s" contains an unsupported character (allowed: identifiers, numbers, + - * / ( ) . ,).', formula);
  end
  mathFuns = {'sin', 'cos', 'tan', 'asin', 'acos', 'atan', 'atan2', 'sinh', ...
    'cosh', 'tanh', 'exp', 'log', 'log10', 'log2', 'sqrt', 'cbrt', 'pow', ...
    'fabs', 'abs', 'fmax', 'fmin', 'fmod', 'floor', 'ceil', 'round', 'trunc', 'hypot', 'copysign'};
  paramNames = {};
  if ~isempty(params)
    paramNames = {params.name};
  end
  inputNames = cell(1, inputCount);
  for k = 1:inputCount
    inputNames{k} = ['in', int2str(k - 1)];
  end
  % Walk every identifier token; classify it as a function call or a variable.
  tokenStarts = regexp(formula, '[A-Za-z_][A-Za-z0-9_]*');
  tokens = regexp(formula, '[A-Za-z_][A-Za-z0-9_]*', 'match');
  hasCalls = false;
  for k = 1:numel(tokens)
    tok = tokens{k};
    isCall = ngen_token_is_call(formula, tokenStarts(k), tok);
    if isCall
      if ~any(strcmp(mathFuns, tok))
        error('ngen:invalidFormulaFormulaUsesUnknownFunction', 'formula uses unknown function "%s".', tok);
      end
      hasCalls = true;
    else
      known = any(strcmp(inputNames, tok)) || any(strcmp(paramNames, tok)) ...
        || strcmp(tok, 'dt') || strcmp(tok, 't') ...
        || (~isempty(stateName) && strcmp(tok, stateName));
      if ~known
        error('ngen:invalidFormulaFormulaUsesUnknownSymbol', 'formula uses unknown symbol "%s" (declare it as an input, a parameter, dt, t or the state).', tok);
      end
    end
  end
  info = struct();
  info.hasCalls = hasCalls;
  % C++ handler expression: bare locals, integer abs mapped to fabs.
  info.handlerExpr = regexprep(formula, '\<abs\>', 'fabs');
  % Codegen step expression: map every symbol to its placeholder. Map the state
  % first, then parameters, then inputs and dt/t (word-boundary anchored, so the
  % order only matters to avoid re-touching an already substituted token).
  step = regexprep(formula, '\<abs\>', 'fabs');
  if ~isempty(stateName)
    step = regexprep(step, ['\<', stateName, '\>'], ['{state:', stateName, '}']);
  end
  for k = 1:numel(paramNames)
    if ischar(params(k).default)
      repl = ['{param:', paramNames{k}, '}'];
    else
      repl = ['{param:', paramNames{k}, ':', ngen_num_to_c(params(k).default), '}'];
    end
    step = regexprep(step, ['\<', paramNames{k}, '\>'], repl);
  end
  for k = 1:inputCount
    step = regexprep(step, ['\<in', int2str(k - 1), '\>'], ['{in', int2str(k - 1), '}']);
  end
  step = regexprep(step, '\<dt\>', '{dt}');
  step = regexprep(step, '\<t\>', '{t}');
  info.stepExpr = step;
end
%=============================================================================
function tf = ngen_token_is_call(formula, startIdx, tok)
  % A token is a function call when the next non-space character is '('.
  j = startIdx + length(tok);
  n = length(formula);
  while j <= n && (formula(j) == ' ' || formula(j) == sprintf('\t'))
    j = j + 1;
  end
  tf = (j <= n) && (formula(j) == '(');
end
%=============================================================================
