%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% jsonPath = ngen_write_external_libs(MODULEDIR, LIBS, INCS)
%   Write MODULEDIR/external_libs.json, the third-party library wiring of a
%   generated builtin module:
%     { "includes": [ <INCS...> ], "libraries": [ <LIBS...> ] }
%   The generated builder.m and ngen.build read it and pass these include
%   directories and libraries to dlgeneratemake, next to the Nelson SDK ones.
%   Paths are written with forward slashes. Returns the written file path.
function jsonPath = ngen_write_external_libs(MODULEDIR, LIBS, INCS)
  L = {};
  L{end + 1} = '{';
  L{end + 1} = ['  "includes": ', ngen_json_path_list(INCS), ','];
  L{end + 1} = ['  "libraries": ', ngen_json_path_list(LIBS)];
  L{end + 1} = '}';
  jsonPath = [ngen_fwd_slash(MODULEDIR), '/external_libs.json'];
  ngen_txt_to_file([strjoin(L, char(10)), char(10)], jsonPath);
end
%=============================================================================
function txt = ngen_json_path_list(paths)
  if isempty(paths)
    txt = '[]';
    return
  end
  if ischar(paths)
    paths = {paths};
  end
  items = cell(1, numel(paths));
  for k = 1:numel(paths)
    items{k} = jsonencode(ngen_fwd_slash(char(paths{k})));
  end
  txt = ['[', strjoin(items, ', '), ']'];
end
%=============================================================================
