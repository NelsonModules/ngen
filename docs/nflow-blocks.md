# nflow block libraries

[Back to the README](../README.md)

## `created = ngen.blocklib(NAME, DESTINATION)`

Scaffold an nflow block plugin library named `NAME` under the existing
directory `DESTINATION`. This is not a classic Nelson module (no `module.json`
/ `loader.m`): it is a shared-library plugin loaded at runtime by nflow via the
C ABI declared in `BlockPlugin.h`. With no options it contains one sample
algebraic Gain block.

```
NAME/
  library.json          ("native": "NAME", one sample block)
  NAME.cpp              (plugin C ABI: nfGetAbiVersion, nfGetBlockHandlers, ...)
  CMakeLists.txt        (build scaffold - adapt it)
  blocks.js             (optional SVG renderer)
  README.md
```

ngen only scaffolds the tree; it does not compile the generated C/C++ sources.

The generated `CMakeLists.txt` is a parameterized build: pass
`-DNELSON_ROOT=/path/to/nelson` (a Nelson tree/install providing
`modules/nflow_blocks/src/include`, `modules/commons/src/include` and
`bin/x64/libnlsNflow_blocks.*`) and it configures, builds, and installs the
plugin next to `library.json`. To use it in a simulation, register the
directory that contains the plugin folder with `NFlow.addlibrarypath(dir)`,
then `sim()` a diagram that uses the block.

### Multiple blocks from a specification (`'Blocks'`)

Pass `'Blocks', SPEC` to generate a library of several blocks. `SPEC` is either
a struct array (one element per block) or a character vector / string naming a
JSON file that holds an array of block specs. Each block spec accepts:

| Field | Meaning | Default |
| --- | --- | --- |
| `type` | block type, a valid identifier (unique in the library) | required |
| `label` | palette label | `type` |
| `inputs` / `outputs` | a port count, or a port list (`{x,y,side}` structs) | `1` / `1` |
| `params` | a struct mapping parameter name -> default value (numeric or a string choice), or a struct array with `name`/`default` fields | none |
| `phases` | cellstr of nflow phases (`INIT`/`OUTPUT`/`ALGEBRAIC`/`AFTER_STEP`/`UPDATE`) | `{'ALGEBRAIC'}`, or `{'INIT','OUTPUT'}` for a stateful block |
| `formula` | a scalar expression (see below) driving the handler and codegen | none (pass-through stub) |
| `state` | `{name, init}` (or just a name) marks a stateful accumulator | none (algebraic) |
| `inputDefault` | value read on an unconnected input | `0` |

For each block ngen emits, into the same tree, `library.json` listing every
block, a single `NAME.cpp` implementing and registering one handler per block,
a placeholder SVG icon per block under `icons/` (referenced by each block's
`"icon"`), and a `blocks.js` renderer stub per block.

```
spec(1) = struct('type','scale','label','Scale','params',struct('gain',2), ...
                 'phases',{{'ALGEBRAIC'}},'formula','gain * in0');
spec(2) = struct('type','accum','label','Accumulator', ...
                 'phases',{{'INIT','OUTPUT'}},'formula','acc + in0', ...
                 'state',struct('name','acc','init',0));
created = ngen.blocklib('mylib', tempdir(), 'Blocks', spec);
ngen.doctor(created)   % validates library.json against the nflow schema
```

### Block-from-spec: handler and C/Rust codegen from a `formula`

A `formula` is a scalar expression over the inputs `in0`, `in1`, ..., the
declared parameter names, the simulation `dt` and `t`, and (for a stateful
accumulator) the state name. It generates:

- the simulation handler body: inputs, parameters and `dt`/`t` are read into
  locals, the formula is assigned to the output, and (for a `state` block) the
  accumulator is initialised in `INIT` and updated in `OUTPUT`;
- the codegen template exported through `nfGetBlockCodegen(type, lang)`,
  mapping the formula to the `{in0}` / `{param:name:dflt}` / `{state:name}` /
  `{dt}` / `{t}` placeholder syntax that `nflow_codegenerate` expands. C is
  always emitted; Rust is emitted for the pure-arithmetic subset.

Supported subset: scalar algebraic blocks and a simple stateful accumulator
(state holds the previous output), with `+ - * / ( )` and a whitelist of scalar
math functions (`sin`, `cos`, `exp`, `sqrt`, `fmin`, `fmax`, `fabs`, ...). An
unknown symbol or an unsupported character is rejected with
`ngen:invalidFormula` before anything is written. Out of scope (left for
hand-editing): vector/matrix signals, multi-output formulas, general stateful
dynamics beyond the accumulator, and Rust codegen for math functions.

## Turn C functions into nflow blocks: `result = ngen.cblocks(HEADERPATH, NAME, DESTINATION)`

`ngen.cblocks` turns the scalar functions of a C header into draggable nflow
simulation blocks. Each C function that is a pure algebraic scalar map, with
`N` real scalar inputs (`double` / `float` / `intN` / `uintN` / `logical`) and
one real scalar return value, becomes a block whose `ALGEBRAIC` handler reads
the input ports, calls the native C function directly and drives the output
port. The generated plugin `#include`s the header (in an `extern "C"` block) and
links the C library, so the native symbol is executed inside the simulation.

It combines the other verbs: `ngen.fromheader` parses the header, the
`ngen.blocklib` plugin scaffolding is reused for `library.json` / `blocks.js` /
icons, the native-call handlers are generated into `<NAME>.cpp`, the C library
is wired into the plugin CMake with the `ngen.extension` external-library
pattern, and `ngen.doctor` validates the manifest.

Functions that are not a simple scalar map (a pointer, array, string,
opaque-handle or complex parameter or return, or a `void` return) cannot be
expressed as a scalar block. They are skipped, and each one is reported with a
reason in `result.skipped`.

```matlab
% double dbl(double x);  double addd(double a, double b);  void noop(int* p);
res = ngen.cblocks('mathmaps.h', 'mymaths', tempdir());
res.blocks              % {'dbl', 'addd'}   (noop is skipped: void return)
ngen.doctor(res.library).ok
```

Options: `'Library'` / `'IncludeDir'` (the C library to link and its headers; a
`.c`/`.cpp` source file is compiled into the plugin, and a prebuilt
`.lib`/`.a`/`.so`/`.dll`/`.dylib` is linked), `'Include'` / `'Exclude'` (which
C functions to bind, by regexp), `'Namespace'` (prefix the block types),
`'Build'` (compile the plugin), plus the metadata / `'Typemap'` / `'Directives'`
options passed to `ngen.fromheader`. With `'Build', true` the generated `dbl`
block calls the native `double dbl(double)`, so a diagram
`constant(3) -> dbl -> toWorkspace` outputs `6`. See the runnable example
`examples/c_function_as_nflow_block.m`.
