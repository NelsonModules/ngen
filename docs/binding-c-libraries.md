# Binding C and C++ libraries

[Back to the README](../README.md)

## Binding opaque handles and structs

Many C libraries expose an opaque handle: the public header forward-declares
a struct and hands you a pointer to it from a constructor, which you pass back to
every other call and finally free. The concrete struct stays hidden in the `.c`
file:

```c
typedef struct Ctx Ctx;      /* Ctx is incomplete: a handle */
Ctx* ctx_new(int seed);      /* create */
int  ctx_next(Ctx* ctx);     /* use    */
void ctx_free(Ctx* ctx);     /* free   */
```

ngen binds this with the `opaque` `TYPE`. An opaque handle is carried across
the ABI as the raw pointer and represented on the Nelson side as a `uint64`
scalar holding the pointer value:

- an opaque input is read as a `uint64` scalar and cast back to the raw
  pointer (`(void*)(uintptr_t)value`), passed by value to the native symbol;
- an opaque output (a returned handle) casts the returned pointer to a
  `uint64` scalar (`(uint64)(uintptr_t)ret`).

Use `CALLING = 'byval'` (the ordinary C ABI, and the default `ngen.fromheader`
picks for a C header). The ABI type emitted is `void*`, which is compatible with
any object pointer under C linkage, so no header or forward declaration of the
opaque struct is needed. `opaque` has no `_array` form.

`ngen.fromheader` recognizes the handle patterns: a
`typedef struct Ctx Ctx;`, a bare `struct Ctx;` forward declaration, and `void*`
all bind as `opaque`. The create / use / free API above therefore binds end to
end without a stub or a wrapper. A user `'Typemap'` can also mark
any type name `'opaque'` to force it (or `'skip'` to opt out with a stub).

On the Nelson side a handle is a plain `uint64` scalar. Hold it in a variable,
pass it to the functions that use it, and pass it to the destructor when done:

```
h = mylib.ctx_new(int32(41));   % a uint64 handle
v = mylib.ctx_next(h);          % use the handle
mylib.ctx_free(h);              % release it
```

The `uint64` value is the pointer. Treat it as opaque (do not do arithmetic
on it), and call the library's destructor exactly once. `ngen.extension` with
`'ObjectApi'` wraps the same API in a `classdef` object that frees the handle
when the object is deleted; see
[From a C handle API to a Nelson object](#from-a-c-handle-api-to-a-nelson-object)
below. That object is built on the `uint64` convention described here.

## Binding transparent structs

Where an opaque handle hides the struct, a transparent struct is a defined
record of plain scalar fields that the caller fills in and reads back, such as a
config or options struct, or a small point/vector:

```c
typedef struct Config { double gain; int offset; } Config;
void  config_scale(const Config* in, Config* out);  /* read in, fill out */
struct Point { double x; double y; };
struct Point make_point(double x, double y);         /* returned by value */
```

ngen binds this with the `struct` `TYPE`. The struct shape is carried on the
VARIABLE's `STRUCT` descriptor. The generator emits the C struct definition into
the builtin source and marshals field by field to and from a Nelson scalar
`struct`:

```
V.NAME = 'in';  V.TYPE = 'struct';  V.MODE = 'input';
V.STRUCT = struct('NAME', 'Config', ...
  'FIELDS', struct('NAME', {'gain', 'offset'}, 'TYPE', {'double', 'int32'}), ...
  'PASS', 'pointer');   % 'pointer' (const Config* / Config*) or 'value' (Config)
```

- an input struct (`const Config*`, or by-value `Config`) validates the
  Nelson scalar struct and reads each field into a C struct;
- an output struct (a non-`const` `Config*` the function fills, or a struct
  returned by value) is built back into a Nelson `struct` after the call;
- an in_out struct (a non-`const` `Config*`) is read in and written back.

Besides a flat scalar field, a record field may be:

- a fixed-size scalar array `T v[N]`: add `LENGTH` to the field and it binds
  to a Nelson field holding an `N`-element row vector (length-validated on read):

  ```
  'FIELDS', struct('NAME', {'v', 'tag'}, 'TYPE', {'double', 'int32'}, 'LENGTH', {3, []})
  % C: struct Vec3 { double v[3]; int tag; };  Nelson: struct('v', [1 2 3], 'tag', int32(7))
  ```

- a nested record: add a nested `STRUCT` descriptor to the field (`TYPE`
  `'struct'`). It is marshalled recursively and the C record definitions are
  emitted in dependency order:

  ```
  pt   = struct('NAME', 'Point', 'FIELDS', struct('NAME', {'x','y'}, 'TYPE', {'double','double'}));
  rect = struct('NAME', 'Rect', 'PASS', 'pointer', 'FIELDS', ...
    struct('NAME', {'origin','w','h'}, 'TYPE', {'struct','double','double'}, ...
           'LENGTH', {[],[],[]}, 'STRUCT', {pt, [], []}));
  % Nelson: struct('origin', struct('x',3,'y',4), 'w',5, 'h',6)
  ```

- a union: set `STRUCT.KIND = 'union'`; every member is exposed as a Nelson
  field. A union is overlapping storage, so only one member is meaningful at a
  time (the one the native code last wrote). A union is normally an
  output/return, and reading a member the code did not set reinterprets the bytes.

With the python backend, which captures the record declarations in
`report.structs`, `ngen.fromheader` recognizes a `const Config*` /
`Config*` / by-value / returned struct or union of a defined record, including
nested-record fields (recursively) and fixed-size scalar array fields, and binds
it as `struct` instead of stubbing it. A non-`const` pointer defaults to `in_out`
(confirm the direction with a `Directives` `mode`).
On the Nelson side a bound struct is a plain scalar `struct`:

```
cfg = struct('gain', 2.5, 'offset', int32(7));
out = mylib.config_scale(cfg);   % out.gain, out.offset
p   = mylib.make_point(3.0, 4.0);
```

**Scope.** A field may be a flat scalar (`double`, `single`, `logical`,
`int8`..`int64`, `uint8`..`uint64`), a fixed-size scalar array `T v[N]`, or a
nested record (struct or union). The following field kinds are out of scope:
bitfields, pointers-in-struct, flexible array members, arrays-of-record and
multi-dimensional array fields. A field of one of these kinds keeps the parameter
a stub, or is rejected with `ngen:invalidStruct`. `struct` has no `_array` form.

## From a C handle API to a Nelson object

The `uint64` handle is low-level: you hold the handle, pass it to every call,
and must free it exactly once. `ngen.extension` with `'ObjectApi', true` turns
the same flat create / use / free API into a Nelson object:

```
r = ngen.extension('ctx.h', 'ctxmod', dest, 'Library', lib, ...
      'ObjectApi', true, 'Build', true);
addmodule(r.module, 'ctxmod');

o = Ctx(int32(41));   % ctx_create, stores the uint64 handle inside the object
o.set(int32(7));      % ctx_set(handle, 7)
o.get()               % ctx_get(handle) -> 7
delete(o);            % RAII: ctx_destroy(handle) frees the native object
```

After generating the flat builtins, ngen detects the classes in the API and
emits, for each handle type `T`, a `functions/@T/T.m` file containing a
`classdef T < handle` facade:

- the private `handle_` (a `uint64`) holds the native pointer;
- the constructor `T(args)` calls the create builtin and stores the handle
  (a function that returns a `T` handle and takes no `T` handle);
- each method `obj.m(x)` forwards to the flat builtin with the handle inserted
  at its native argument position (a function that takes a `T` handle; the
  method name is its C name without the leading `T_` prefix, `ctx_get` -> `get`);
- the destructor `delete(obj)` calls the destroy builtin (a function that
  takes a `T` handle and whose C name matches
  `free` / `destroy` / `close` / `release` / `delete` / `dispose`), then sets
  the handle to null, which prevents a double free (RAII).

The classification is reported in `r.classes` (name, handle type, constructors,
methods, destructor), `r.flatFunctions` (what stayed flat) and
`r.classification`. Only a type with both a constructor and a method becomes
a class. A class with a constructor but no destructor still binds, with a
warning, but the handle is not freed on delete. The flat builtins are still
generated and callable; the facade is added alongside them. Pass a struct
instead of `true` to steer detection (`.role.<cfunc>`, `.method.<cfunc>`,
`.class.<key>`).

> Note: in the current interpreter, `clear obj` does not synchronously invoke a
> handle class's destructor, so call `delete(obj)` to release the native resource
> at a known point. The generated `delete` is idempotent (guarded on the null
> handle), so an extra `delete` or a later `clear` is safe.


## `descriptors = ngen.fromheader(HEADERPATH)`

Generate a draft `FUNCTIONS` descriptor array from a C header, using a
lightweight pure-`.m` prototype parser (no external dependency, no toolchain).
The parser reads the header, strips comments, preprocessor lines and
storage/attribute/calling-convention wrappers (including `extern "C"`), joins
multi-line prototypes, and maps each C function prototype onto the ngen
descriptor `TYPE` vocabulary.

```
descriptors = ngen.fromheader('mylib.h');
descriptors = ngen.fromheader('mylib.h', 'Module', 'mylib', 'Namespace', 'Mylib');
[descriptors, report] = ngen.fromheader('mylib.h', 'Output', 'mylib_draft.json');
descriptors = ngen.fromheader({'a.h', 'b.h'});   % or a directory of *.h
```

`HEADERPATH` may be a single header file, a cellstr / string array of
header files, or a directory (every `*.h` in it is parsed). The descriptors
of all headers are concatenated, and a `typedef` in one header resolves when
used in another.

Name-value options:

- `'Module'` (char): `MODULE_NAME` for every function (default: derived from the
  header basename or the directory name).
- `'Namespace'` (char): `NELSON_NAMESPACE` for every function (default: `''`).
- `'Language'` (char): `'c'` (default and, for now, the only supported value).
- `'Include'` (char): a regexp; bind only functions whose C name matches
  (default: all).
- `'Exclude'` (char): a regexp; skip functions whose C name matches. Skipped
  prototypes are omitted and counted in `report.skipped`.
- `'StripPrefix'` (char): when set (e.g. `'mylib_'`), `NELSON_NAME` drops this
  leading prefix while `SYMBOL` keeps the full C name (default:
  `NELSON_NAME == SYMBOL`).
- `'Typemap'` (struct | char): a user type-name -> ngen `TYPE` registry (see
  [Refining a binding](#refining-a-binding-typemaps-and-directives)).
- `'Directives'` (struct | char): a directive set in the style of a SWIG `.i`
  file that resolves the draft ambiguities declaratively (see
  [Refining a binding](#refining-a-binding-typemaps-and-directives)).
- `'Backend'` (char): the C-parsing backend: `'m'` (default, the pure-`.m`
  parser), `'python'` (force the optional `pycparser` backend) or
  `'auto'` (use `python` when available, else fall back to `.m`). See
  [Full-fidelity parsing with the optional Python backend](#full-fidelity-parsing-with-the-optional-python-backend).
- `'AutoInstall'` (logical, default `true`): allow the python preflight to run
  `pip install pycparser` into the configured interpreter. Set `false` to forbid
  it; a missing `pycparser` then falls back to `.m`.
- `'Output'` (char): when given, also write the draft to this `.json` path and a
  companion `<basename>.todo.md` listing every `TODO` and every stubbed
  (non-goal) prototype.

The optional second output `report` is a struct with `descriptorCount`, a
`stubs` struct array (`SIGNATURE`, `REASON`), a `warnings` cellstr summary, and a
confidence summary: `functionCount`, `cleanCount` (functions with 0 `TODO`),
`needsReviewCount` (`>= 1` `TODO`), `stubCount`, `skipped` (omitted by
`Include` / `Exclude` / `ignore`) and `todoCounts` (a per-function `NELSON_NAME` /
`TODO_COUNT`). It also carries `backend` (the parser actually used, `'m'` or
`'python'`) and `backendMessages` (a cellstr trace of every preflight step). The
python backend also captures `structs` and `enums` (the struct / union
and enum declarations found in the header) for struct / opaque-handle code
generation. When a `'Directives'` set is given it also carries a `directives`
struct (`resolvedTodoCount`, `remainingTodoCount`, `modeOverrides`,
`dimensionOverrides`, `callingOverrides`, `warnings`); see
[Refining a binding](#refining-a-binding-typemaps-and-directives).

A Doxygen doc-comment (`/** */`, `/*! */` or a run of `///` / `//!`
lines) immediately preceding a prototype is parsed:

- `@param[in]` / `@param[out]` / `@param[in,out]` (also `\param`) set that
  `VARIABLE`'s `MODE` with no `TODO`, overriding the pointer heuristic;
- `@brief`, `@param` and `@return` descriptions are captured onto per-`VARIABLE`
  `DESCRIPTION` and function-level `DESCRIPTION` / `RETURN_DESCRIPTION` fields;
- when `ngen.gateway(..., 'EmitHelp', true)` runs on such a descriptor, the
  generated per-builtin help page is filled with the param/return
  descriptions instead of placeholders;
- a fully documented prototype is emitted clean (no banner, `TODO_COUNT` 0);
  an undocumented header gets the heuristic `MODE` / `TODO` and no
  `DESCRIPTION` fields.

**Type analysis.** Beyond the base mapping, the parser also:

- resolves simple local typedef aliases (`typedef <base> <name>;`, including
  chains such as `typedef unsigned long ulong_t;`) before mapping; struct /
  union / function-pointer typedefs stay non-goal stubs;
- links an array to an adjacent size scalar: an array parameter next to a
  size/dimension scalar (`n`, `m`, `len`, `size`, `lda`, ...) gets a draft
  `DIMENSION_M = 1`, `DIMENSION_N = '<size>'` (still flagged to confirm) instead
  of empty. With the opt-in `'InferDimensions'` name-value (default off) the same
  adjacent pattern instead binds the size scalar as an inferred length
  (`COUNTOF` the array): the length is computed from the array's element count
  and dropped as a Nelson input, so the builtin takes only the vector;
- uses an object-like `#define` integer constant to fill a fixed array
  extent (`double buf[NDIM]`); function-like / expression macros are out of
  scope.

The result is a draft: confirm `MODE` and `DIMENSION_*`. A C header does not
encode input/output intent (`double* x` may be an input, an output, or in-out)
nor array dimensions, so every descriptor carries a `TODO` channel: a top-level
`TODO` banner and a per-`VARIABLE` `TODO` cellstr. The parser applies documented
defaults and flags every inference:

- a C header is read as an ordinary by-value ABI, so every descriptor gets
  `CALLING = 'byval'` (scalars by value, the return value captured); the Fortran
  path stays `'byref'`;
- by-value scalar -> `input`; a non-void return -> a synthesized `output`
  variable named `<function>_result` (captured from the native return);
- `const T*` / `const T[]` -> `<type>_array`, `input`;
- non-`const` `T*` / `T[]` -> `<type>_array`, `in_out` (+ TODO to confirm
  in/out/in-out); array `DIMENSION_M` / `DIMENSION_N` are left empty (+ TODO);
- `const char*` -> `character`, `input`; non-`const` `char*` -> `character`,
  `in_out` (+ TODO); a `const char*` return -> `character`, `output` (+ TODO,
  needs manual string marshalling);
- `long` / `unsigned long` / `size_t` and similar types are platform-width: a
  documented default is chosen (`int32` / `uint32` / `uint64`) with a TODO;
- size/leading-dimension parameter names (`n`, `m`, `lda`, `size`, ...) stay
  `input` scalars but get a TODO suggesting a `local` `MODE` bound to an array
  dimension.

An opaque handle (an incomplete struct used through a pointer:
`typedef struct Ctx Ctx;`, a bare `struct Ctx;` forward declaration, or
`void*`) binds as the `opaque` `TYPE`, so a create / use / free API is
bound instead of stubbed (see [Binding opaque handles and structs](#binding-opaque-handles-and-structs)).

A transparent record (a defined `struct` or `union` used by
`const T*` / `T*` / by value / returned by value) binds as the `struct` `TYPE`
when the record declaration is captured (the python backend populates
`report.structs`). It is marshalled field by field to/from a Nelson `struct`
instead of stubbed, including nested-record fields (recursively) and fixed-size
scalar array fields (see [Binding transparent structs](#binding-transparent-structs)).
A non-`const` record pointer defaults to `in_out` (+ TODO).

Non-goal prototypes are never dropped silently. Each is reported as a stub
carrying the raw signature and the reason. A function-pointer parameter stub
names the parameter and notes that it needs a hand-written wrapper; ngen
does not generate callback trampolines. Out of scope (flagged as stubs): a
record with an out-of-scope field (a pointer, bitfield, flexible array,
array-of-record or multi-dimensional array field), function pointers and
function-pointer typedefs, variadic functions, `T**`, `long double`, and C++
constructs. Simple `typedef` aliases, opaque-handle typedefs, and object-like
integer `#define` constants are understood (see Type analysis above);
function-like and expression macros are not expanded. After confirming the
`TODO` items, pass the descriptor to `ngen.gateway`.

## Refining a binding: typemaps and directives

Two options replace the manual review of the draft with a reproducible,
declarative workflow, similar to a SWIG `.i` interface file. Instead of editing
the generated C++, you describe the resolutions once and re-run.

`'Typemap'` is a user type-name registry: a struct (or a path to a JSON
object) mapping a C base-type spelling onto an ngen `TYPE`:

```matlab
% real_t has no typedef in this header; size_t should be int64 here.
tm = struct('real_t', 'double', 'size_t', 'int64', 'MyHandle', 'opaque');
D = ngen.fromheader('mylib.h', 'Typemap', tm);
```

Each key is a C base-type spelling: a library alias (`real_t`), a platform
type (`size_t`), or a struct/handle name (`MyHandle`). Each value is an ngen
`TYPE` (`double`, `int64`, `double_array`, ...), the `opaque` marker (bind the
type as an opaque handle, a `uint64` scalar; see
[Binding opaque handles and structs](#binding-opaque-handles-and-structs)), or
the `skip` marker (a deliberate opt-out: a function that uses the type is stubbed
with an explicit reason instead of an "unknown type" message). Precedence is
user typemap > resolved typedef > built-in table, so a typemap entry wins
over both what a `typedef` would resolve to and the built-in default (e.g.
`size_t` -> `uint64`).
A pointer to a mapped scalar becomes its `_array` variant, as in the
built-in path. A typemap maps a type name to an ngen `TYPE`, not arbitrary C
marshalling code; custom per-type marshalling is a future extension.

`'Directives'` is the SWIG `.i` analog: a struct (or a path to a JSON object)
whose optional blocks resolve the remaining ambiguities:

| block | effect |
| --- | --- |
| `rename` | C function name -> `NELSON_NAME` (per-function; more specific than `StripPrefix`). |
| `ignore` | a list of C function names to skip (complements the `Exclude` regexp). |
| `mode` | override a parameter's `MODE`: `{"func": {"y": "output"}}`; clears the MODE `TODO`. |
| `dimensions` | bind an array parameter's dims: `{"func": {"y": {"m": 1, "n": "n"}}}` (or the N-D form `{"y": {"dimensions": [1, "n", "k"]}}`); clears the dimension `TODO`. |
| `typemap` | inline the same type overrides as `'Typemap'`, so one file carries everything. |
| `calling` | override `CALLING` (`'byref'` / `'byval'`) per function. |
| `namespace` / `module` | global overrides. |

Apply order: parse -> typemap/typedef -> directives
(`rename` / `ignore` / `mode` / `dimensions` / `calling`). A directive that
references an unknown function or parameter produces a warning in `report`, not a
hard error, so a directives file can evolve alongside the header.

The round trip:

```matlab
% 1. Draft once - see the TODO list.
[D, report] = ngen.fromheader('widgets.h', 'Output', 'widgets_draft.json');

% 2. Write a small directives file (widgets.directives.json) resolving each TODO,
%    then re-run: the descriptors come out CLEAN, no TODO.
[D, report] = ngen.fromheader('widgets.h', 'Directives', 'widgets.directives.json');
report.directives.remainingTodoCount   % 0
```

The `report.directives` struct notes `resolvedTodoCount`, `remainingTodoCount`,
`modeOverrides`, `dimensionOverrides`, `callingOverrides` and its own unknown-
reference `warnings`. `ngen.extension` accepts the same `'Typemap'` /
`'Directives'` options and passes them through, so a documented header with
directives binds end to end. A runnable end-to-end example is
`examples/refine_a_binding.m` (with `examples/fixtures/widgets.h` and its
`widgets.directives.json`).

## Full-fidelity parsing with the optional Python backend

The default `'m'` backend is a lightweight pure-Nelson regular-expression front
end, with no dependency and no toolchain. It cannot always tell a const pointer
to mutable data (`double * const x`, in-out) from a pointer to const data
(`const double * x`, input), nor fully classify a function pointer hidden behind a
typedef. The optional `'python'` backend parses the header with the
[`pycparser`](https://github.com/eliben/pycparser) C parser instead, so the
pointee-`const` vs pointer-`const` distinction, the indirection level, the
typedef-resolved base type and the function-pointer classification are exact.

`ngen` stays pure-`.m`: it only orchestrates Python through `python_engine` and
reads back JSON (a bundled `functions/+ngen/private/ngen_pycparse.py` does the
parsing). The structured result is reconstructed into an unambiguous normalized
prototype and fed through the same `TYPE` table, typemap, typedef, dimension
linking, Doxygen merge, `MODE` inference and directive logic as the `.m` parser.
Both backends therefore share one downstream contract and the same `ngen.gateway`
(including its Nelson help and test generation).

```matlab
% 'python' forces the backend; 'auto' uses it when available, else falls back.
[D, report] = ngen.fromheader('mylib.h', 'Module', 'mylib', 'Backend', 'auto');
report.backend            % 'python' when pycparser is available, else 'm'
report.backendMessages    % a trace of every preflight step
report.structs            % struct / union declarations captured for struct codegen
```

**Preflight and bootstrap.** Before using the backend, `ngen` checks the whole
chain and proceeds only when every step succeeds. Otherwise it falls back to the
`.m` parser with a reported message:

1. `python_engine` is available (`pyenv`);
2. a Python interpreter (`>= 3.10`) is configured through `pyenv`; otherwise run
   `pyenv('Version', '<path-to-python>')` and retry;
3. `pycparser` is importable;
4. if it is missing and `'AutoInstall'` is `true` (the default), it is installed
   on demand (`pip install pycparser`) into the configured interpreter. This side
   effect is reported; set `'AutoInstall', false` to forbid it.

Every step is recorded in `report.backendMessages`, and `report.backend` names the
parser that actually ran. A runnable example that works with or without Python
(via `Backend='auto'`) is `examples/parse_with_python_backend.m`.

The install above is lazy: it happens on the first call that needs the backend.
Installing `ngen` with the module manager installs no Python packages; they live
in your own `pyenv()`-configured Python and are not bundled with `ngen`. To
provision them in advance (offline, in CI, or to avoid the first-call delay), use
[`ngen.provision`](#report--ngenprovision):

```matlab
ngen.provision('check')            % diagnose only, install nothing
ngen.provision()                   % ensure pycparser (the C backend)
ngen.provision('CppSupport', true) % also ensure libclang (the C++ backend)
ngen.provision('AutoInstall', false) % diagnose + report what it WOULD install
```

It returns a `report` struct (`.ok`, `.python`, `.pycparser`, `.libclang`,
`.messages`). It never throws for a missing optional package or an unconfigured
`pyenv` (both are reported with guidance), and it never configures `pyenv`
itself (that is your environment choice). See `examples/provision_python_backend.m`.

### `report = ngen.provision(...)`

Check and, on demand, install `ngen`'s optional Python dependencies so the
Python-backed verbs are ready before their first use: `pycparser` for the C
full-fidelity backend and, with `'CppSupport', true`, `libclang` (`clang.cindex`)
for the C++ backend (`ngen.cppclass`). It is the explicit counterpart to the lazy
auto-install: same packages, same `pyenv()`-configured interpreter, run when you
choose. `'check'` has no side effect (report only); the default `'ensure'`
installs a missing package when `'AutoInstall'` is `true`. An unknown action is the
only error it raises (`ngen:invalidAction`).

## `result = ngen.extension(HEADERPATH, NAME, DESTINATION)`

Wrap a whole third-party C library into a complete builtin module in one call,
by composing the other verbs.

```
result = ngen.extension('myext.h', 'myextmod', destination, ...
    'Library', 'build/Release/myext.lib', ...
    'IncludeDir', 'include', ...
    'Build', true);
```

The pipeline is:

1. `descriptors = ngen.fromheader(HEADERPATH, 'Module', NAME, 'Namespace', ns)`:
   the draft descriptor array from the header (pure-`.m` parser, no toolchain);
2. `moduleDir = ngen.module(NAME, DESTINATION, 'Kind', 'builtin', ...)`: scaffold
   the builtin module tree;
3. `ngen.gateway(descriptors, moduleDir)`: fill `builtin/` with the generated
   wrapper (`<name>Builtin.cpp/.hpp`) and `Gateway.cpp`;
4. wire the external library into the module's CMake build (see below);
5. optionally `ngen.build(moduleDir)`.

Name-value options:

- `'Library'` (char | cellstr): path(s) to the external library to link. A
  static library is simplest: its symbols link straight into the builtin gateway
  shared library, with no runtime DLL-path issue.
- `'IncludeDir'` (char | cellstr): include dir(s) where `HEADERPATH`'s
  declarations resolve.
- `'Namespace'` (char, default `''`): `NELSON_NAMESPACE` for every builtin.
- `'Force'` (logical, default false): overwrite `DESTINATION/NAME` if present.
- `'DryRun'` (logical, default false): write nothing; return the planned paths
  and the draft descriptors only.
- `'Build'` (logical, default false): run `ngen.build` at the end.
- `'Typemap'` / `'Directives'`: passed through to `ngen.fromheader` (step 1);
  see [Refining a binding](#refining-a-binding-typemaps-and-directives).

**External-library wiring.** `ngen.extension` writes an `external_libs.json` in
the module with the extra include directories and libraries (paths
forward-slashed):

```
{
  "includes": ["/abs/include"],
  "libraries": ["/abs/build/Release/myext.lib"]
}
```

The generated `builder.m` and `ngen.build` read this optional file and pass its
entries to `dlgeneratemake`, next to the Nelson SDK includes and libraries. When
the file is absent (a plain `ngen.module` scaffold), no extra entries are added.
There is no `CMakeLists.txt` to edit: the Nelson macro `dlgeneratemake`
generates it in `build/` at each build.

`result` is a struct: `.module` (the module dir), `.descriptors` (the draft),
`.todos` / `.warnings` (the ambiguities to confirm), `.stubs`,
`.externalLibsFile`, `.todoFile` (a `<NAME>.todo.md` checklist written in the
module) and, when `'Build'` is true, `.artifacts` (the built gateway library).
With `'DryRun'` it returns `.plannedPaths` and the draft, and writes nothing.

The descriptors come from `ngen.fromheader`, so the same caveat applies: a C
header does not encode input/output intent or array dimensions. For a clean
header (unambiguous scalar prototypes) the binding is ready as is and `.todos`
is empty. Otherwise confirm the flagged `MODE` / `DIMENSION_*` (listed in
`.todos` and in `<NAME>.todo.md`) and re-run `ngen.gateway` before relying on
the binding.

A C header describes an ordinary by-value ABI, so `ngen.fromheader` (and
therefore `ngen.extension`) defaults every C descriptor to `CALLING = 'byval'`:
scalar inputs are passed by value, arrays by pointer, and the native return value
is captured. For a header `int myext_add(int a, int b);` the linked
implementation is the plain `int myext_add(int a, int b)`, with no wrapper. To
bind a Fortran / SLICOT-style by-reference library instead, generate from a
hand-written descriptor with `CALLING = 'byref'` (the default when the field is
absent) via `ngen.gateway`; see the calling convention table in
[gateway.md](gateway.md).

## `result = ngen.cppclass(HEADERPATH, MODULE, DESTINATION)`

`ngen.cppclass` binds C++ classes to a Nelson `classdef`. It parses the public
class(es) of a C++ header with clang and generates a Nelson `classdef < handle`:

```
c = Counter(int32(41));      % construct the native C++ object
c.next()                     % 42   (drives the real C++ method)
c.add(int32(2), int32(3))    % 5
delete(c)                    % runs the C++ destructor
```

**Prerequisites.** Unlike `ngen.fromheader`, there is no pure-Nelson C++ parser,
so `ngen.cppclass` requires `clang.cindex` (the `libclang` Python binding)
through Nelson's `python_engine`. A preflight configures it: it needs a Python
configured through `pyenv`, then tests `import clang.cindex`. When the binding is
missing and `'AutoInstall'` is true (the default), it runs
`pip install libclang` (the `libclang` wheel bundles `clang.cindex` and the
native library) into that interpreter and retries. If it cannot be provisioned,
the verb raises `ngen:clangRequired`. To install it in advance (offline
or CI) instead of on first call, run `ngen.provision('CppSupport', true)`.

The pipeline composes the other verbs:

1. preflight `clang.cindex`;
2. parse the header: each public class yields its constructors, public
   non-static scalar methods, and destructor;
3. generate an `extern "C"` shim `.cpp`: `<Class>_new` (calls `new Class(...)`
   and returns the pointer), `<Class>_<method>` (calls
   `((Class*)self)->method(...)`), `<Class>_delete` (calls `delete (Class*)self`),
   each body wrapped in `try { ... } catch (...) { ... }` so a C++ exception
   cannot cross the C boundary;
4. `ngen.module` (builtin) scaffold;
5. `ngen.gateway` of the shim functions: the object is carried as an opaque
   `uint64` handle (see [Binding opaque handles and structs](#binding-opaque-handles-and-structs))
   and args/returns are scalars. The shim `.cpp` is placed in `builtin/cpp/`, so
   the module build (every `builtin/cpp/*.cpp`) compiles it with the gateway;
6. generate `functions/@<Class>/<Class>.m`, a `classdef < handle` whose
   constructor stores the handle, whose methods forward `obj.handle` to the shim
   builtins, and whose `delete` frees the object;
7. wire the header include dir and (with `'Library'`) the implementation library
   into the module build (`external_libs.json`, read by `builder.m` and
   `ngen.build`), and optionally `ngen.build`.

```
r = ngen.cppclass('counter.hpp', 'counterlib', destination, ...
    'Library', 'build/Release/counter.lib', ...
    'Build', true);
addmodule(r.module, 'counterlib');
c = Counter(int32(41));   c.next();   delete(c);
```

`result` is a struct: `.module`, `.header`, `.classes` (per-class descriptors:
bound constructors/methods, `.skipped` members with a reason, destructor),
`.descriptors` (the gateway `FUNCTIONS`), `.shimFile`, `.classdefFiles`,
`.externalLibsFile`, `.preflight` and (with `'Build'`) `.artifacts`. With
`'DryRun'` it returns the plan and the descriptors, and writes nothing.

**Overloading.** Overloaded constructors and methods are disambiguated by a
numeric suffix on the shim builtin (`Class_scale_1`, `Class_scale_2`). The
generated classdef dispatches by argument count and, for several overloads
sharing a count, by the class of the supplied arguments (`isa(x,'int32')`
vs `isa(x,'double')`, ...). Pass typed values (`c.area(int32(2))`,
`c.area(2.5)`) to select an overload. Overloads distinguishable only by C++
types that map to the same Nelson class resolve to the first one.

**Inheritance.** A class deriving from one public, non-virtual base also binds
the base's public methods on the derived wrapper (the shim calls them
through the derived pointer). Multiple inheritance, a virtual base and a
non-public base are rejected with a reason (the derived class still binds its
own members).

**Bounded STL.** `std::string` and `std::vector<T>` (T a real numeric scalar)
are marshalled as method / constructor parameters and as returns: a
`std::string` <-> a Nelson char row-string, a `std::vector<arith>` <-> a Nelson
numeric vector. A container return is carried across as an opaque handle to a
heap copy and read back through module-wide `ngen_stl_*` accessor builtins
(`size` -> element copy -> `free`).

**Current scope.** Bound: a class (or several independent classes) with scalar
by-value or bounded-STL constructor/method parameters and a scalar, `void` or
bounded-STL return, single public non-virtual inheritance, a public destructor,
and simple namespace qualification. A member with an unsupported signature is
skipped with a reason (in `result.classes{k}.skipped`), not a hard failure. The
following are not handled:

- templates (as user types);
- overloads distinguishable only by C++ types that share a Nelson class;
- multiple / virtual / non-public inheritance (single public non-virtual
  inheritance is bound);
- nested STL containers, `std::map`, iterators, smart pointers, non-const STL
  references, and non-numeric / complex / logical `std::vector` elements
  (`std::string` and `std::vector<arith>` are bound);
- by-value class parameters and returns;
- operator overloading;
- exceptions as Nelson errors (only a basic `catch (...)` returning a zeroed /
  null sentinel);
- static methods;
- namespaces beyond simple qualification.
