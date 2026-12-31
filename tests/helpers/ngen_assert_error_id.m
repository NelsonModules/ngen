%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% Asserts that COMMAND, evaluated in the caller workspace, raises IDENTIFIER.
% Error messages are localized, so tests compare identifiers only.
function ngen_assert_error_id(command, identifier)
  raised = '';
  try
    evalin('caller', command);
  catch ex
    raised = ex.identifier;
  end
  assert_isequal(raised, identifier);
end
%=============================================================================
