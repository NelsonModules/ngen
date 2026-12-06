%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% scan = ngen_wrap_scan_dir(DIRECTORY)
%   Scan a directory target for the header ngen.wrap should wrap and, when
%   present, a native library to link. Returns a struct SCAN:
%     .header   the chosen header path (a '.h' is preferred, then '.hpp'/'.hxx'/
%               '.hh'), or '' when none is found.
%     .library  cellstr of a library found next to it ('.lib'/'.a'/'.so'/'.dll'/
%               '.dylib'), or {} when none is found.
%
%   Only the top level of the directory is scanned (a shallow, predictable rule);
%   pass a header path directly to ngen.wrap for anything more specific.
function scan = ngen_wrap_scan_dir(DIRECTORY)
  directory = ngen_fwd_slash(char(DIRECTORY));
  scan = struct('header', '', 'library', {{}});

  headerExtsPref = {'.h', '.hpp', '.hxx', '.hh', '.h++'};
  libExts = {'.lib', '.a', '.so', '.dll', '.dylib'};

  entries = ngen_wrap_dir_files(directory);

  % Choose the header by preference order, and the first name alphabetically
  % within a given extension for a stable result.
  for e = 1:numel(headerExtsPref)
    match = ngen_wrap_first_with_ext(entries, headerExtsPref{e});
    if ~isempty(match)
      scan.header = ngen_fwd_slash([directory, '/', match]);
      break
    end
  end

  % Collect any linkable libraries.
  libs = {};
  for k = 1:numel(entries)
    [~, ~, ext] = fileparts(entries{k});
    if any(strcmpi(libExts, ext))
      libs{end + 1} = ngen_fwd_slash([directory, '/', entries{k}]); %#ok<AGROW>
    end
  end
  scan.library = libs;
end
%=============================================================================
% Return the plain file names (not directories) at the top level of DIRECTORY,
% sorted, as a cellstr.
function names = ngen_wrap_dir_files(directory)
  names = {};
  listing = dir(directory);
  for k = 1:numel(listing)
    if ~listing(k).isdir
      names{end + 1} = listing(k).name; %#ok<AGROW>
    end
  end
  names = sort(names);
end
%=============================================================================
% The first name in NAMES whose extension equals EXT (case-insensitive), or ''.
function match = ngen_wrap_first_with_ext(names, ext)
  match = '';
  for k = 1:numel(names)
    [~, ~, e] = fileparts(names{k});
    if strcmpi(e, ext)
      match = names{k};
      return
    end
  end
end
%=============================================================================
