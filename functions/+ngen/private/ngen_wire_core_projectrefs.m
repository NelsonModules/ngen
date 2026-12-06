%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% wired = ngen_wire_core_projectrefs(MODULEDIR)
%   Auto-wire the extra core-module include directories and Visual Studio
%   ProjectReferences an internal builtin needs. It scans the generated builtin
%   sources (MODULEDIR/builtin/cpp and MODULEDIR/builtin/include) for
%   #include "<header>" of a core-module header that lives OUTSIDE the fixed set
%   the builtin template hard-codes, resolves each against
%   ngen_core_module_include_map(), and injects, into MODULEDIR/builtin/c/*.vcxproj,
%   the missing <AdditionalIncludeDirectories> entries (in all four config
%   blocks) and the missing <ProjectReference> items - never duplicating what the
%   template already carries. The needed modules are processed sorted by name so
%   the emitted project stays deterministic.
%
%   This is a NO-OP for an external or flat destination (no builtin/c/*.vcxproj),
%   so a plain ngen.module / ngen.gateway output stays byte-identical. Returns a
%   cellstr describing each wiring performed (empty when nothing changed).
function wired = ngen_wire_core_projectrefs(MODULEDIR)
  wired = {};
  moduleDir = ngen_fwd_slash(char(MODULEDIR));
  vcxDir = [moduleDir, '/builtin/c'];
  if ~isdir(vcxDir)
    return
  end
  ents = dir([vcxDir, '/*.vcxproj']);
  if isempty(ents)
    return
  end
  vcxPath = [vcxDir, '/', ents(1).name];
  content = fileread(vcxPath);

  includedHeaders = ngen_scan_source_includes(moduleDir);
  if isempty(includedHeaders)
    return
  end
  map = ngen_core_module_include_map();

  % Resolve the distinct core modules the includes require (dedupe by module),
  % then sort by module name for a deterministic emission.
  needed = struct('module', {}, 'includeDir', {}, 'vcxproj', {}, 'guid', {});
  seen = {};
  for hi = 1:numel(includedHeaders)
    idx = ngen_find_module_for_header(map, includedHeaders{hi});
    if idx == 0
      continue
    end
    m = map(idx).module;
    if any(strcmp(seen, m))
      continue
    end
    seen{end + 1} = m;
    needed(end + 1) = struct('module', m, 'includeDir', map(idx).includeDir, ...
      'vcxproj', map(idx).vcxproj, 'guid', map(idx).guid);
  end
  if isempty(needed)
    return
  end
  [~, order] = sort({needed.module});
  needed = needed(order);

  changed = false;
  for k = 1:numel(needed)
    n = needed(k);
    % Include directory: append to every ClCompile block that does not carry it.
    if ~contains(content, n.includeDir)
      content = strrep(content, '</AdditionalIncludeDirectories>', ...
        [';', n.includeDir, '</AdditionalIncludeDirectories>']);
      changed = true;
      wired{end + 1} = ['include directory for ', n.module];
    end
    % ProjectReference: add it when neither the referenced vcxproj nor its GUID
    % is already present.
    refBasename = ngen_last_path_part(n.vcxproj);
    if ~contains(content, refBasename) && ~contains(content, n.guid)
      content = ngen_insert_project_reference(content, n.vcxproj, n.guid);
      changed = true;
      wired{end + 1} = ['ProjectReference for ', n.module];
    end
  end
  if changed
    filewrite(vcxPath, content, 'unix');
  end
end
%=============================================================================
% Collect the distinct header basenames #included by the generated builtin
% sources (builtin/cpp/*.c|*.cpp and builtin/include/*.hpp|*.h).
function hdrs = ngen_scan_source_includes(moduleDir)
  hdrs = {};
  dirs = {[moduleDir, '/builtin/cpp'], [moduleDir, '/builtin/include']};
  patterns = {'*.cpp', '*.c', '*.hpp', '*.h'};
  for d = 1:numel(dirs)
    if ~isdir(dirs{d})
      continue
    end
    for p = 1:numel(patterns)
      ents = dir([dirs{d}, '/', patterns{p}]);
      for e = 1:numel(ents)
        if ents(e).isdir
          continue
        end
        txt = fileread([dirs{d}, '/', ents(e).name]);
        toks = regexp(txt, '#\s*include\s*"([^"]+)"', 'tokens');
        for t = 1:numel(toks)
          base = ngen_last_path_part(toks{t}{1});
          if ~any(strcmp(hdrs, base))
            hdrs{end + 1} = base;
          end
        end
      end
    end
  end
end
%=============================================================================
function idx = ngen_find_module_for_header(map, header)
  idx = 0;
  for k = 1:numel(map)
    if any(strcmp(map(k).headers, header))
      idx = k;
      return
    end
  end
end
%=============================================================================
% Insert a ProjectReference item just after the last existing one, keeping it
% inside the ProjectReference ItemGroup.
function content = ngen_insert_project_reference(content, includePath, guid)
  block = [char(10), '    <ProjectReference Include="', includePath, '">', ...
    char(10), '      <Project>', guid, '</Project>', ...
    char(10), '    </ProjectReference>'];
  marker = '</ProjectReference>';
  positions = strfind(content, marker);
  if isempty(positions)
    return
  end
  insertAt = positions(end) + length(marker) - 1;
  content = [content(1:insertAt), block, content(insertAt + 1:end)];
end
%=============================================================================
function base = ngen_last_path_part(p)
  parts = regexp(char(p), '[/\\]', 'split');
  base = parts{end};
end
%=============================================================================
