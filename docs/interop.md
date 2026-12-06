# Language and tool interop

[Back to the README](../README.md)

Besides binding native C/C++ libraries, `ngen` has an interop track that wraps
callables and tools from other language runtimes as Nelson functions.

## `result = ngen.pywrap('module.function')` - wrap a Python callable

`ngen.pywrap` takes a `'module.function'` target and generates a self-contained
Nelson function that calls that Python callable through Nelson's
`python_engine` (`pyrun` / `pyenv`):

```
dest = tempdir();
ngen.pywrap('math.sqrt', 'Name', 'py_sqrt', 'Dest', dest);
addpath(dest);
y = py_sqrt(16)      % 4 - computed by Python's math.sqrt
```

The generated wrapper imports the module, forwards its arguments positionally and
marshals the result back to a native Nelson value. It does not depend on ngen:
it embeds its own marshalling and its own `pyenv` check, so at run time it needs
only a configured `python_engine`. Generation needs no Python, so `'DryRun'` and
a normal generate run work offline. The wrapper checks `pyenv` at its first call
and raises `ngen:pythonUnavailable` with guidance when Python is not configured.

Marshalling scope, in and out: real numeric scalars and vectors, char row
strings and logicals. On return, a Python `str` becomes a char row, a
`list`/`tuple` of numbers a double row vector, an `int`/`float` a double, a
`bool` a logical, `bytes` a char row and `None` an empty `[]`. Out of scope:
keyword arguments, callbacks / function arguments, N-D arrays, nested /
heterogeneous containers, dictionaries and arbitrary Python objects. For those,
edit the generated wrapper or call `pyrun` directly.

Options: `'Name'`, `'Dest'`, `'Nargin'` (emit an exact `narginchk`), `'Force'`,
`'DryRun'` and the `'Author'`/`'License'`/`'Description'`/`'Version'` header
metadata. See also `ngen.provision`, which provisions the Python environment in
advance.

## `result = ngen.rustcrate(TARGET, NAME, DESTINATION)` - Rust codegen

Scaffold a Rust `cdylib` / `staticlib` crate whose `extern "C"` entry points
match an ngen descriptor. The crate is ready to fill in and link into a Nelson
builtin through the existing `LANGUAGE='rust'` gateway path:

```
dest = tempdir();
h = [dest, '/mylib.h'];
filewrite(h, {'int add(int a, int b);', 'double scale(double x, double factor);'});
r = ngen.rustcrate(h, 'mylib', dest);   % writes Cargo.toml + src/lib.rs
% src/lib.rs now holds, e.g.:
%   #[no_mangle]
%   pub extern "C" fn add(a: i32, b: i32) -> i32 { unimplemented!(...) }
```

`TARGET` is a C header (parsed with `ngen.fromheader`, pure-`.m`, no toolchain)
or a `FUNCTIONS` descriptor struct. Each bindable, by-value function becomes a
`#[no_mangle] pub extern "C" fn` stub with an `unimplemented!()` body, so the
crate compiles as generated. Fill in the bodies, then build and link:

```
cargo build --release   % or ngen.rustcrate(..., 'Build', true) when cargo is present
% then bind the produced library:
% ngen.extension('mylib.h', 'mylib', tempdir(), ...
%     'Library', 'target/release/mylib.lib', 'Language', 'rust');
```

Scope: `extern "C"` scalar and array (raw-pointer) signatures, covering numeric
scalars (`f32`/`f64`, `i8..i64`, `u8..u64`), logicals (`bool`), a char input
(`*const c_char`), an opaque handle (`*mut c_void`) and `_array` pointers
(`*const T` input, `*mut T` output/in-out). Out of scope: Rust structs / traits,
transparent C structs, complex scalars and the by-reference (Fortran) ABI. Such
a function is emitted as a commented stub that names the reason, never with a
wrong signature. With `'Build', true` and `cargo` on `PATH`, `ngen.rustcrate`
runs `cargo build --release` and returns the built library path(s).

## `result = ngen.fmu(FMUPATH)` - FMU import (delegation)

Turn an FMU into a native nflow block by delegating to Nelson's built-in FMU
import (module `nflow_fmi`). `ngen.fmu` validates the target, reads the model
description with `fmiInfo` and produces the block with `fmuToBlock`. ngen does
not parse or simulate FMI itself; this verb only validates the target and calls
`nflow_fmi`. It lets ngen accept an FMU as a target, like a C header or a Rust
crate.

```
fmu = [modulepath('nflow_fmi', 'root'), '/examples/BouncingBall.fmu'];
r = ngen.fmu(fmu);            % r.info = fmiInfo(...); r.block = fmuToBlock(...)
disp(r.block.type)            % 'fmu' - drop it in a diagram and simulate
```

Options (the block-shaping ones are passed to `fmuToBlock`): `'Name'`,
`'LibraryFile'` (also write a one-block `library.json`), `'LibraryId'`,
`'IconDir'`, `'ToBlock'` (default true; `false` only inspects with `fmiInfo`) and
`'DryRun'` (validate and report the plan, call nothing). Importing an FMU
requires `nflow_fmi` (raises `ngen:moduleRequired` when absent); a non-FMU
target raises `ngen:unsupportedTarget`, a missing file
`ngen:existingFileExpected`.

## `result = ngen.mexmodule(NAME, DESTINATION)` - MEX interop

Scaffold a MEX project (a C source with a `mexFunction` entry point plus the
build wiring) built with Nelson's own `mex` command. The generated project is a
working starting point, a trivial "add two real double scalars" `mexFunction`
that the user replaces:

```
dest = tempdir();
r = ngen.mexmodule('myadd', dest, 'Build', true);  % writes myadd.c + build script, compiles
if r.built
  addpath(r.project);
  y = myadd(2, 3)     % 5 with the template body
end
```

A directory `DESTINATION/NAME` is created holding `<NAME>.c` (the `mexFunction`
source and a TODO), `build_<NAME>.m` (compiles with `mex(...)`, guarding the
Windows compiler setup) and `README.md`. With `'Build', true`, ngen ensures a
compiler (`configuremsvc` on Windows), runs `mex()` and returns the built binary
path; when no compiler is found, the build is skipped without an error. Scope: a
basic scalar `mexFunction` template (the full `mxArray` API is available in the
generated source). The verb creates the project; it does not generate arbitrary
MX marshalling.

## `result = ngen.juliawrap('Module.function')` - wrap a Julia callable

The Julia equivalent of `ngen.pywrap`. It takes a `'Module.function'` target and
generates a self-contained Nelson function that calls that Julia callable
through Nelson's `julia_engine` (`jlrun` / `jlenv`):

```
dest = tempdir();
ngen.juliawrap('Base.sqrt', 'Name', 'jl_sqrt', 'Dest', dest);
addpath(dest);
y = jl_sqrt(16)      % 4 - computed by Julia's Base.sqrt
```

The generated wrapper imports the module, forwards its arguments positionally and
marshals the result back. It embeds its own marshalling and `jlenv` check, so at
run time it needs only a configured `julia_engine`. Marshalling scope, in and
out: real numeric scalars and vectors and char row strings (`jlrun` already
returns a Julia scalar as a native number and a Julia `String` as char; a Julia
array comes back as a `jl` handle that the wrapper converts with `double()`).
Out of scope: keyword arguments, N-D arrays, tuples / dictionaries / named
tuples and arbitrary Julia objects. Same options as `ngen.pywrap` (`'Name'`,
`'Dest'`, `'Nargin'`, `'Force'`, `'DryRun'`, header metadata).
