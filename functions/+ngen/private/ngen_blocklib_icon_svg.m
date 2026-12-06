%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% svg = ngen_blocklib_icon_svg(LABEL)
%   Build a simple placeholder SVG icon (a rounded, labeled rectangle) for a
%   generated nflow block. LABEL is the palette label; it is XML-escaped and
%   truncated so it fits the 72x72 tile.
function svg = ngen_blocklib_icon_svg(label)
  txt = ngen_xml_escape(ngen_short_label(label));
  lines = { ...
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 72 72" width="72" height="72">', ...
    '  <rect x="6" y="6" width="60" height="60" rx="10" fill="#EEEDFE" stroke="#AFA9EC" stroke-width="1.5"/>', ...
    ['  <text x="36" y="40" text-anchor="middle" dominant-baseline="middle" font-family="Georgia,serif" font-size="13" fill="#3C3489">', txt, '</text>'], ...
    '</svg>' };
  svg = strjoin(lines, char(10));
end
%=============================================================================
function s = ngen_short_label(label)
  s = char(label);
  if length(s) > 10
    s = s(1:10);
  end
end
%=============================================================================
function out = ngen_xml_escape(in)
  out = char(in);
  out = strrep(out, '&', '&amp;');
  out = strrep(out, '<', '&lt;');
  out = strrep(out, '>', '&gt;');
  out = strrep(out, '"', '&quot;');
  out = strrep(out, '''', '&apos;');
end
%=============================================================================
