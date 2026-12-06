# ngen

Code generator and module scaffolding toolkit for the
[Nelson](https://nelson-lang.github.io/nelson-website/) language.

`ngen` generates the C/Fortran builtin and gateway sources that connect native
functions to a Nelson builtin module. It also creates new modules and nflow
block plugin libraries from embedded templates.

`ngen` replaces `nig` (Nelson Interface Generator), previously shipped with
Nelson, as a separate installable module.

## Quick start

`ngen.wrap` detects the kind of target, calls the matching verb, then builds,
loads and checks the module. With `'Publish', true` it also publishes it.

```
result = ngen.wrap('mylib.h', 'Name', 'mylib', 'Dest', tempdir(), ...
    'Library', 'build/Release/mylib.lib', 'IncludeDir', 'include', ...
    'Build', true);
y = mylib_add(int32(2), int32(3))     % 5
```

| Target | Verb used |
| --- | --- |
| a `.h` C header | `ngen.extension` (with a `classdef` wrapper when the header has a create/use/free API) |
| a `.hpp`/`.hxx` file, or a `.h` with C++ classes | `ngen.cppclass` |
| a `.fmu` file | Nelson FMU import (`fmiInfo`, and `fmuToBlock` with `'ToBlock'`) |
| a directory | looks for a header and a library next to it, then as above |

Without a compiler:

```
ngen.wrap('mylib.h', 'DryRun', true)      % plan and draft descriptors, writes nothing
ngen.wrap('widget.hpp', 'Detect', true)   % kind of target only: 'cpp'
```

`'Publish', true` packages a `.nmz` and publishes it into a local registry
(set `NELSON_NMM_REGISTRY` to the `registry.json` to use).

## Requirements

- Nelson `>= 2.0.0`

## Installation

With the Nelson module manager:

```
nmm('install', 'ngen')
```

or from a local clone:

```
run('/path/to/ngen/loader.m')
```

## Verbs

`ngen.help()` lists the verbs with a one-line summary. Each verb has a help
page (`help ngen.<verb>`). The guides in [`docs/`](docs) describe the options
and generated files in detail.

### Binding native code

| Verb | Purpose | Guide |
| --- | --- | --- |
| `ngen.wrap` | Detect a target, generate, build and load the module | see above |
| `ngen.gateway` | Generate builtin and gateway sources from function descriptors | [gateway](docs/gateway.md) |
| `ngen.fromheader` | Draft function descriptors from a C header | [binding](docs/binding-c-libraries.md#descriptors--ngenfromheaderheaderpath) |
| `ngen.extension` | Wrap a whole C library into a complete builtin module | [binding](docs/binding-c-libraries.md#result--ngenextensionheaderpath-name-destination) |
| `ngen.cppclass` | Bind a C++ class into a Nelson `classdef` | [binding](docs/binding-c-libraries.md#result--ngencppclassheaderpath-module-destination) |
| `ngen.provision` | Check or install the optional Python backends (`pycparser`, `libclang`) | [binding](docs/binding-c-libraries.md#full-fidelity-parsing-with-the-optional-python-backend) |

### Modules

| Verb | Purpose | Guide |
| --- | --- | --- |
| `ngen.newmodule` | Create a module with a graphical wizard or from options | [modules](docs/modules.md) |
| `ngen.module` | Scaffold a standalone module (`macro` or `builtin`) | [modules](docs/modules.md) |
| `ngen.coremodule` | Scaffold an internal module inside a Nelson tree and wire it into the build | [modules](docs/modules.md) |
| `ngen.addmacro` / `ngen.addbuiltin` | Add a `.m` function or builtins to an existing module | [modules](docs/modules.md) |
| `ngen.rename` | Rename a module and rewrite every internal reference | [modules](docs/modules.md) |
| `ngen.build` / `ngen.clean` | Compile a module or plugin, or remove its build artifacts | [modules](docs/modules.md) |
| `ngen.publish` | Package a module into a `.nmz` and publish it into a local registry | [modules](docs/modules.md) |
| `ngen.doctor` / `ngen.lint` | Check the module structure and manifest, or the source conventions | [modules](docs/modules.md) |
| `ngen.info` / `ngen.diff` / `ngen.status` | Inspect a module, preview a regeneration, check freshness | [modules](docs/modules.md) |
| `ngen.version` | Return the ngen version, or bump a module version | [modules](docs/modules.md) |
| `ngen.i18n` | Generate or refresh the locale catalogs of a module | - |
| `ngen.config` | Persistent preferences that prefill the scaffolding verbs | [modules](docs/modules.md) |
| `ngen.templates` | List the embedded and user scaffolding templates | [modules](docs/modules.md) |
| `ngen.watch` | Re-run a generator when a target file changes | [modules](docs/modules.md) |

### nflow blocks

| Verb | Purpose | Guide |
| --- | --- | --- |
| `ngen.blocklib` | Scaffold an nflow block plugin library, optionally from a block spec | [nflow](docs/nflow-blocks.md) |
| `ngen.cblocks` | Turn scalar C functions into nflow simulation blocks | [nflow](docs/nflow-blocks.md) |
| `ngen.fmu` | Import an FMU as an nflow block (delegates to `nflow_fmi`) | [interop](docs/interop.md) |

### Other languages and tools

| Verb | Purpose | Guide |
| --- | --- | --- |
| `ngen.pywrap` | Wrap a Python callable as a Nelson function | [interop](docs/interop.md) |
| `ngen.juliawrap` | Wrap a Julia callable as a Nelson function | [interop](docs/interop.md) |
| `ngen.rustcrate` | Scaffold a Rust crate of `extern "C"` stubs matching a descriptor | [interop](docs/interop.md) |
| `ngen.mexmodule` | Scaffold a MEX project | [interop](docs/interop.md) |
| `ngen.selftest` | Run the embedded examples as a smoke test | - |

## Typical workflows

Bind a C library: draft the descriptors, resolve the open points with a
directives file, then generate, link and build:

```
[D, report] = ngen.fromheader('mylib.h', 'Module', 'mylib');   % draft and TODO list
% write mylib.directives.json to resolve each TODO, then:
r = ngen.extension('mylib.h', 'mylib', tempdir(), ...
    'Directives', 'mylib.directives.json', ...
    'Library', 'build/Release/mylib.lib', 'IncludeDir', 'include', 'Build', true);
```

Create, check and publish a module:

```
m = ngen.module('mymod', tempdir(), 'Author', 'Jane Doe', 'License', 'MIT');
ngen.addmacro(m, 'do_something');
ngen.doctor(m)
ngen.publish(m, 'Registry', '/path/to/registry.json');
```

## Examples

`examples/` contains one script per feature. Each script works in a temporary
directory under `tempdir()`, prints its result and removes its files. Each one
loads `ngen` itself and can be run alone:

```
run('examples/generate_a_c_gateway.m')          % from a Nelson session
nelson-cli --nogui --quiet --file examples/generate_a_c_gateway.m
```

Most examples need no compiler, including `refine_a_binding.m` (typemaps and
directives). `wrap_a_c_library.m` compiles and binds a C library, and
`c_function_as_nflow_block.m` turns a C function into an nflow block and runs it
in a simulation; both need a C/C++ toolchain and are skipped without one.
[`examples/index.json`](examples/index.json) lists every example with its title,
description, tags and requirements in English and French.

## Testing

`tests/` contains structural tests and build tests. The build tests need a C++
toolchain (cmake and the Nelson import libraries); they compile the generated
code and run it, and are skipped when no toolchain is found:

- `test_ngen_blocklib_build`: compiles the generated nflow plugin with cmake,
  simulates `constant -> Gain -> toWorkspace` in a child Nelson process and
  checks that the output equals `gain * input`.
- `test_ngen_blocklib_multi_build`: compiles a plugin with two formula blocks
  (`scale` and `bias`), checks that the shared library exports the plugin ABI,
  then simulates the `scale` block in a child process.
- `test_ngen_cblocks_build`: writes a C library `double dbl(double x)`, turns it
  into an nflow block with `ngen.cblocks`, compiles the plugin, simulates
  `constant(3) -> dbl -> toWorkspace` and checks that the output is `6`.
- `test_ngen_module_builtin_build`: builds a generated builtin module with
  `ngen.build` (`dlgeneratemake` / `dlmake`, as the generated `builder.m` does)
  against the Nelson SDK, loads it and calls the builtin.

## License

LGPL-3.0-or-later. See [LICENSE](LICENSE).
