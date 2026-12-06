%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% lines = ngen_struct_c_definition(NGEN_FUNCTION)
%   Emit the C record definition(s) for every transparent-struct VARIABLE of
%   NGEN_FUNCTION. Each unique record NAME is emitted once (deduplicated when the
%   same record is used by several parameters or nested inside several records),
%   in DEPENDENCY ORDER: a nested record is emitted before the record that
%   contains it (a stable post-order over the field graph), so the generated C is
%   always well-formed and deterministic. Returned as a column cellstr, empty when
%   the function binds no struct. Field C types come from the ngen type table so
%   the layout matches the record the native library declares.
function lines = ngen_struct_c_definition(NGEN_FUNCTION)
  lines = {};
  emitted = {};
  for k = NGEN_FUNCTION.VARIABLES(:)'
    if ~strcmp(k.TYPE, 'struct')
      continue
    end
    S = ngen_struct_desc(k);
    % Post-order over the nested-record graph: dependencies first, deduped.
    [ordered, emitted] = ngen_collect_records(S, emitted, {});
    for r = ordered(:)'
      lines = [lines, ngen_emit_record_definition(r{1})]; %#ok<AGROW>
    end
  end
  lines = lines(:);
end
%=============================================================================
% Post-order collection of S and every record it nests, skipping any NAME already
% in EMITTED (a global dedup) and using SEEN to guard against a cycle. Returns the
% records to emit (dependencies first) as a cell array and the grown EMITTED set.
function [ordered, emitted] = ngen_collect_records(S, emitted, seen)
  ordered = {};
  if any(strcmp(emitted, S.NAME)) || any(strcmp(seen, S.NAME))
    return
  end
  seen = [seen, {S.NAME}];
  for f = S.FIELDS(:)'
    if strcmp(f.FKIND, 'record')
      [sub, emitted] = ngen_collect_records(f.RECORD, emitted, seen);
      ordered = [ordered, sub]; %#ok<AGROW>
    end
  end
  emitted = [emitted, {S.NAME}];
  ordered = [ordered, {S}];
end
%=============================================================================
% Emit a single 'typedef struct NAME { ... } NAME;' (or 'typedef union ...')
% block plus the trailing separator, as a cellstr.
function lines = ngen_emit_record_definition(S)
  lines = {};
  lines{end + 1} = ['typedef ', S.KIND, ' ', S.NAME];
  lines{end + 1} = '{';
  for f = S.FIELDS(:)'
    switch f.FKIND
      case 'array'
        lines{end + 1} = ['    ', f.CTYPE, ' ', f.NAME, '[', int2str(f.LENGTH), '];']; %#ok<AGROW>
      otherwise
        % 'scalar' and 'record' both declare '    <ctype> <name>;'; for a record
        % field CTYPE is the nested record spelling.
        lines{end + 1} = ['    ', f.CTYPE, ' ', f.NAME, ';']; %#ok<AGROW>
    end
  end
  lines{end + 1} = ['} ', S.NAME, ';'];
  lines{end + 1} = '//=============================================================================';
end
%=============================================================================
