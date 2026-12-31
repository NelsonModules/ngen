% SPDX-License-Identifier: LGPL-3.0-or-later
% CI entry point. The exit code is the test status.
root = fileparts(fileparts(nfilename('fullpath')));
try
  run([root, '/builder.m']);
  run([root, '/loader.m']);
  status = test_run('ngen');
catch ex
  disp(ex.message);
  status = false;
end
exit(double(~status));
