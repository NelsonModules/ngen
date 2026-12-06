%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% detection = ngen_wrap_detect_kind(TARGET, LANGUAGE)
%   Decide how ngen.wrap should route TARGET and resolve the header / library it
%   should wrap. Returns a struct DETECTION:
%     .kind     'fmu' | 'cpp' | 'c'
%     .header   the header to bind (empty for an FMU)
%     .library  cellstr of a library discovered next to a directory target
%     .target   the resolved target path (forward slashes)
%
%   Routing rules (in order):
%     - a directory        -> the first header inside it is found (see
%                             ngen_wrap_scan_dir) and used as the resolved target;
%                             a sibling library, when present, is reported.
%     - a '.fmu' file      -> 'fmu' (delegated to the native FMU import).
%     - LANGUAGE 'cpp'/'c' -> forces the route for a header.
%     - a C++ header ext
%       ('.hpp'/'.hxx'/...) -> 'cpp'.
%     - a '.h' header      -> 'cpp' when it declares C++ classes (see
%                             ngen_wrap_header_has_cpp), else 'c'.
%     - a '.c' file        -> 'c'.
%   Anything else raises ngen:unsupportedTarget.
function detection = ngen_wrap_detect_kind(TARGET, LANGUAGE)
  target = char(TARGET);
  language = lower(char(LANGUAGE));
  detection = struct('kind', '', 'header', '', 'library', {{}}, 'target', ngen_fwd_slash(target));

  resolveTarget = target;
  if isdir(target)
    scan = ngen_wrap_scan_dir(target);
    detection.library = scan.library;
    if isempty(scan.header)
      error('ngen:noHeaderInDirectory', 'ngen.wrap: no C or C++ header (*.h / *.hpp / *.hxx) found in the directory "%s".', target);
    end
    resolveTarget = scan.header;
    detection.target = ngen_fwd_slash(scan.header);
  end

  [~, ~, ext] = fileparts(resolveTarget);
  ext = lower(ext);

  if strcmp(ext, '.fmu')
    detection.kind = 'fmu';
    detection.header = '';
    detection.target = ngen_fwd_slash(resolveTarget);
    return
  end

  if strcmp(language, 'cpp')
    detection.kind = 'cpp';
  elseif strcmp(language, 'c')
    detection.kind = 'c';
  else
    switch ext
      case {'.hpp', '.hxx', '.hh', '.h++', '.cpp', '.cc', '.cxx', '.c++'}
        detection.kind = 'cpp';
      case '.h'
        if ngen_wrap_header_has_cpp(resolveTarget)
          detection.kind = 'cpp';
        else
          detection.kind = 'c';
        end
      case '.c'
        detection.kind = 'c';
      otherwise
        error('ngen:unsupportedTargetNgenWrapUnsupportedTarget', 'ngen.wrap: unsupported target "%s". Expected a .h / .hpp / .hxx header, a .fmu file or a directory containing one.', target);
    end
  end
  detection.header = ngen_fwd_slash(resolveTarget);
  detection.target = ngen_fwd_slash(resolveTarget);
end
%=============================================================================
