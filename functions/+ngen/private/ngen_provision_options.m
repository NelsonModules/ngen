%=============================================================================
% Copyright (c) 2016-present Allan CORNET (Nelson)
%=============================================================================
% This file is part of the ngen module for Nelson.
%=============================================================================
% LICENCE_BLOCK_BEGIN
% SPDX-License-Identifier: LGPL-3.0-or-later
% LICENCE_BLOCK_END
%=============================================================================
% opts = ngen_provision_options(...)
%   Parse and validate ngen.provision's name-value options with an arguments
%   block. Kept in its own file because ngen.provision accepts an OPTIONAL bare
%   leading action token ('check') which the public verb strips before delegating
%   the remaining name-value pairs here (a leading positional and trailing
%   name-value pairs cannot be mixed in one arguments block).
%
%   Options:
%     'CppSupport' (logical, default false)  also ensure libclang (clang.cindex)
%                  for the C++ path (ngen.cppclass), not only pycparser.
%     'AutoInstall'(logical, default true)   allow installing a missing package;
%                  when false, provision diagnoses and reports what WOULD be
%                  installed without touching the interpreter.
function opts = ngen_provision_options(opts)
  arguments
    opts.CppSupport (1,1) {mustBeNumericOrLogical} = false
    opts.AutoInstall (1,1) {mustBeNumericOrLogical} = true
  end
end
%=============================================================================
