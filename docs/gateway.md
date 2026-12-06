# Generating gateways from descriptors

[Back to the README](../README.md)

## `ngen.gateway(FUNCTIONS, DESTINATION)`

Generate `<name>Builtin.cpp`, `<name>Builtin.hpp` and `Gateway.cpp` from a
struct-array description of the native functions to expose.

```
NGEN_FUNCTION = struct();
NGEN_FUNCTION.NELSON_NAME = 'example_sum';
NGEN_FUNCTION.NELSON_NAMESPACE = 'Example';   % optional
NGEN_FUNCTION.MODULE_NAME = 'example';
NGEN_FUNCTION.SYMBOL = 'sum';
NGEN_FUNCTION.LANGUAGE = 'fortran';           % 'c', 'fortran', 'cpp' or 'rust'

NGEN_FUNCTION.VARIABLES = struct([]);
NGEN_FUNCTION.VARIABLES(1).NAME = 'A';
NGEN_FUNCTION.VARIABLES(1).TYPE = 'int32';    % see the supported-types table below
NGEN_FUNCTION.VARIABLES(1).MODE = 'input';    % input | output | in_out | local

NGEN_FUNCTION.VARIABLES(2).NAME = 'OUTPUT';
NGEN_FUNCTION.VARIABLES(2).TYPE = 'int32';
NGEN_FUNCTION.VARIABLES(2).MODE = 'output';

ngen.gateway(NGEN_FUNCTION, tempdir());
```

If `DESTINATION` contains `builtin/cpp` and `builtin/include` subdirectories,
the sources are written into the standard module layout; otherwise they are
written flat into `DESTINATION`.

**Supported variable types.** Each `TYPE` names a Nelson numeric class; append
`_array` for an m-by-n matrix argument (a flat, column-major native buffer).
For `output`/`local` arrays, set `DIMENSION_M` / `DIMENSION_N` (numbers, or C
expression strings evaluated in the generated wrapper). All classes below are
"flat": the native symbol receives a contiguous `C type *` (complex is
interleaved `[re, im]`, binary-compatible with Fortran `COMPLEX*8/*16` and C99
`_Complex`).

**N-D arrays (`DIMENSIONS`).** For more than two dimensions, set the optional
`DIMENSIONS` field instead of `DIMENSION_M` / `DIMENSION_N`: a cell/array of
dimension expressions (length >= 1), each an integer literal or a C expression
string (e.g. a native dimension-variable dereference `'*M_ptr'`). The generated
wrapper then builds the result, and the input dimension check, from an
N-dimensional `Dimensions` object using all the entries.

```
NGEN_FUNCTION.VARIABLES(2).TYPE = 'double_array';
NGEN_FUNCTION.VARIABLES(2).MODE = 'output';
NGEN_FUNCTION.VARIABLES(2).DIMENSIONS = {2, 3, 4};   % a 3-D result
```

**Inferred dimensions (`COUNTOF`).** A length or dimension parameter does not
have to be passed from Nelson when it is the element count of a companion array.
Give the length VARIABLE a `COUNTOF` field naming that companion: the generated
builtin computes `n = <companion>.elementCount()` into a local and forwards it to
the native call, so a native signature such as
`double sumN(const double *x, int n)` is called from Nelson with the vector
alone. The length VARIABLE is not a Nelson input, and `nargincheck` drops by
one. Scope: a 1-D vector length inferred from one companion array; the length
`TYPE` must be a scalar numeric class. A dimension expression may also reference
`count_of(<companion>)` (in `DIMENSION_M` / `DIMENSION_N` or a `DIMENSIONS`
entry), which resolves to `<companion>.elementCount()`. This can be used to size
an output array like its companion input.

```
NGEN_FUNCTION.VARIABLES(1).NAME = 'x';
NGEN_FUNCTION.VARIABLES(1).TYPE = 'double_array';
NGEN_FUNCTION.VARIABLES(1).MODE = 'input';
NGEN_FUNCTION.VARIABLES(2).NAME = 'n';
NGEN_FUNCTION.VARIABLES(2).TYPE = 'integer';
NGEN_FUNCTION.VARIABLES(2).MODE = 'input';
NGEN_FUNCTION.VARIABLES(2).COUNTOF = 'x';            % n = x.elementCount()
% an output vector sized like x:
NGEN_FUNCTION.VARIABLES(3).DIMENSION_N = 'count_of(x)';
```

`ngen.fromheader` binds this pattern automatically with the opt-in
`'InferDimensions'` name-value (default off): a `const` array immediately
followed by a size-driver scalar (e.g. `f(const double* x, int n)`) binds `n` as
`COUNTOF x`. Only this unambiguous adjacent pattern is matched.

| `TYPE`                     | Nelson class | C type                 |
| -------------------------- | ------------ | ---------------------- |
| `character`                | char (row)   | `const char *` (UTF-8) |
| `logical` / `logical_array`| logical      | `logical` (`uint8_t`)  |
| `int8` / `int8_array`      | int8         | `int8`                 |
| `int16` / `int16_array`    | int16        | `int16`                |
| `int32` / `int32_array`    | int32        | `int32`                |
| `int64` / `int64_array`    | int64        | `int64`                |
| `uint8` / `uint8_array`    | uint8        | `uint8`                |
| `uint16` / `uint16_array`  | uint16       | `uint16`               |
| `uint32` / `uint32_array`  | uint32       | `uint32`               |
| `uint64` / `uint64_array`  | uint64       | `uint64`               |
| `single` / `single_array`  | single       | `single` (`float`)     |
| `double` / `double_array`  | double       | `double`               |
| `dcomplex` / `dcomplex_array` | double (complex) | `std::complex<double>` |
| `scomplex` / `scomplex_array` | single (complex) | `std::complex<float>`  |
| `integer` / `integer_array` | int32       | `int` (legacy alias of `int32`) |
| `opaque`                   | uint64       | `void *` (an opaque handle; see [binding](binding-c-libraries.md#binding-opaque-handles-and-structs)) |
| `struct`                   | struct       | a C `struct` / `union` (scalar, array and nested fields; see [binding](binding-c-libraries.md#binding-transparent-structs)) |

`character` is input-only and has no `_array` form (2-D char needs a transcode
helper). `integer` / `integer_array` are kept as backward-compatible aliases of
`int32` that keep the historical plain-`int` C spelling. `opaque` binds an
opaque C handle (a `Foo*` / `void*`) as a `uint64` scalar and has no `_array`
form; see [Binding opaque handles and structs](binding-c-libraries.md#binding-opaque-handles-and-structs).
`struct` binds a transparent C `struct` / `union` (scalar, fixed-size scalar
array and nested-record fields) to a Nelson `struct`, marshalled field-by-field,
and has no `_array` form; see
[Binding transparent structs](binding-c-libraries.md#binding-transparent-structs).

**Variadic arguments (`VARIADIC`).** A VARIABLE may carry an optional logical
`VARIADIC` flag. A trailing `VARIADIC` input is a `varargin`: it collects
zero or more trailing scalar arguments of its declared numeric `TYPE` into a
`std::vector<c_type>` buffer and forwards two native arguments (the buffer
pointer and an `int` element count), so a native signature such as
`double sumN(const double *values, int count)` binds directly. The generated
builtin uses a `nargincheck` range (the fixed inputs as the lower bound, no
upper bound) and the gateway table marks nargin `-1`. A trailing `VARIADIC`
output is the symmetric `varargout`: the buffer is sized by the requested
output count (`nLhs` beyond the fixed outputs), forwarded as `(buffer, count)`,
and each element is returned as a scalar output (`nargoutcheck` range, gateway
nargout `-1`). At most one variadic input and one variadic output are allowed,
each the last of its positional group; the `TYPE` must be a scalar numeric class
(no `_array`, `character`, complex, `opaque` or `struct`). Set the flag
explicitly on every element of the `VARIABLES` array: a Nelson struct-array
grows by propagating the last set field value, so an absent flag on a later
element is unreliable.

```
NGEN_FUNCTION.CALLING = 'byval';
NGEN_FUNCTION.VARIABLES(1).NAME = 'values';
NGEN_FUNCTION.VARIABLES(1).TYPE = 'double';
NGEN_FUNCTION.VARIABLES(1).MODE = 'input';
NGEN_FUNCTION.VARIABLES(1).VARIADIC = true;    % varargin (must be the last input)
NGEN_FUNCTION.VARIABLES(2).NAME = 'result';
NGEN_FUNCTION.VARIABLES(2).TYPE = 'double';
NGEN_FUNCTION.VARIABLES(2).MODE = 'output';
NGEN_FUNCTION.VARIABLES(2).VARIADIC = false;   % ordinary scalar return
```

A C `...` prototype cannot be marshalled generically, so `ngen.fromheader` keeps
a C variadic function as a precise stub. It is never bound as `varargin`.

**Name-value options (`NAMEVALUE`).** A VARIABLE may carry an optional logical
`NAMEVALUE` flag. A `NAMEVALUE` input is a trailing named option: the
generated builtin collects the trailing `'Name', value` pairs (after the fixed
positional inputs), matches each name, applies the option's `DEFAULT` when it is
absent, type-checks the scalar value and runs an optional `VALIDATOR`. All of
this happens at the top of the wrapper, before the fixed inputs are read. An
option crosses the native ABI exactly like an ordinary scalar input, so a native
signature such as `double scaleopt(double x, double tol, int iters)` binds `x`
positionally and `tol` / `iters` as options. Each option requires a `DEFAULT` (a
C literal such as `'1.0'`, `'10'` or a C string literal `'"auto"'`); its `TYPE`
must be a scalar numeric, `logical` or `character` class (no `_array`, complex,
`opaque` or `struct`). An optional `VALIDATOR` is a C++ boolean expression using
`$` for the option value (for example `'$ >= 0.0'`); when it is false the
wrapper raises an error. An unknown name or an odd trailing count is an error.
The gateway table marks nargin `-1` and the builtin enforces the bounded range
`[fixed, fixed + 2*options]`. Name-value options must follow the fixed
positional inputs and cannot be combined with a variadic input in the same
function.

```
NGEN_FUNCTION.CALLING = 'byval';
NGEN_FUNCTION.VARIABLES(1).NAME = 'x';
NGEN_FUNCTION.VARIABLES(1).TYPE = 'double';
NGEN_FUNCTION.VARIABLES(1).MODE = 'input';
NGEN_FUNCTION.VARIABLES(1).NAMEVALUE = false;  % positional input
NGEN_FUNCTION.VARIABLES(2).NAME = 'tol';
NGEN_FUNCTION.VARIABLES(2).TYPE = 'double';
NGEN_FUNCTION.VARIABLES(2).MODE = 'input';
NGEN_FUNCTION.VARIABLES(2).NAMEVALUE = true;   % 'tol', <value> option
NGEN_FUNCTION.VARIABLES(2).DEFAULT = '1e-6';   % applied when absent
NGEN_FUNCTION.VARIABLES(2).VALIDATOR = '$ >= 0.0';  % optional check
```

**Calling convention (`CALLING`).** An optional per-function field selects the
native ABI the wrapper targets:

| `CALLING`          | native ABI |
| ------------------ | ---------- |
| `'byref'` (default, or absent) | Fortran / SLICOT by-reference: every scalar is passed as a pointer (inputs first, then the synthesized result pointer), and the native return value is ignored. |
| `'byval'`          | ordinary C by-value: scalar inputs are passed by value (dereferenced), array parameters keep their pointer, and the native symbol's return value is captured into the synthesized scalar output (no result-pointer argument). |

```
NGEN_FUNCTION.CALLING = 'byval';   % bind a normal C library
```

For a header `int add(int a, int b);`, `'byref'` links against
`void/int add(const int *a, const int *b, int *result)`, while `'byval'` links
against the ordinary `int add(int a, int b)`. Any value other than `'byref'` /
`'byval'` raises `ngen:invalidCallingConvention`. Array outputs and `in_out`
variables stay pointer arguments in both conventions; only the single scalar
output synthesized from a non-void return is captured under `'byval'`.

**Native language (`LANGUAGE`).** `'c'` and `'fortran'` are the historical pair
(`'fortran'` appends the trailing-underscore symbol form). `'cpp'` and `'rust'`
are also accepted and bind through the same `extern "C"` (C-linkage) path as
`'c'`: the plain symbol name inside the generated `extern "C"` block, with
`byref`/`byval` and the type mapping unchanged. The binding target must be an
`extern "C"` entry point:

- C++: declare the bound function `extern "C"`, or provide an `extern "C"`
  wrapper around the C++ implementation. C++ name mangling and overloaded
  symbols are out of scope: they are compiler-specific and impractical to
  generate.
- Rust: export the function with `#[no_mangle] pub extern "C" fn ...`.

For `'cpp'` and `'rust'`, the generated source carries a short language note
documenting this contract; `'c'` and `'fortran'` output has no such note. An
unknown `LANGUAGE` is rejected (`ngen:invalidFunctionDefinition`).

**Not generated as flat native arguments** (out of scope in this phase):
`string`, `cell` and `struct` are reference types stored as `ArrayOf*` and must
be marshalled element-wise, and `sparse` is an Eigen CSC matrix that would have
to be densified on entry and rebuilt on exit. None of them maps onto a single
`(T*, rows, cols)` native symbol, so they need hand-written marshalling rather
than the generic thin wrapper.

**JSON descriptors.** Besides a struct array, the first argument may be a path
to a single `.json` descriptor file or a directory of `.json` descriptor files.
Files are decoded with `jsondecode(...,'-file')` and concatenated into the
`FUNCTIONS` struct array, then generated exactly as with the struct form (this
generalizes the SLICOT regeneration pattern):

```
ngen.gateway('descriptors/slicot_ab.json', 'slicot');   % single file
ngen.gateway('descriptors', 'slicot');                  % batch: every *.json
```

A path that does not exist raises `ngen:descriptorPathNotFound`; an empty
descriptor directory raises `ngen:noDescriptorsFound`.

**Per-builtin help and test stubs.** When `DESTINATION` is a module layout, the
optional name-values `'EmitHelp'` and `'EmitTests'` (both default `false`) also
emit, per function, a help XML stub at `help/en_US/xml/<NELSON_NAME>.xml` and a
test skeleton at `tests/test_<NELSON_NAME>.m`.

```
ngen.gateway(FUNCTIONS, 'mymod', 'EmitHelp', true, 'EmitTests', true);
```

**Smart generated tests.** The `'SmartTests'` name-value (default `false`) is a
separate option. Instead of the `'EmitTests'` skeleton, it emits a
property-based test per builtin at `tests/test_<NELSON_NAME>.m`. Once the module
is built and loaded, the test calls the builtin and checks three properties:

1. Fuzz valid inputs, no crash. For each argument, a set of representative
   in-domain values is generated from its `TYPE` (`0`, `1`, `-1`, the integer
   min/max, a few deterministic in-range values, `0.5` / `-2.5` / `pi` for
   floats, `true` / `false` for `logical`, a couple of complex values, short
   strings for `character`). The capped cartesian product is iterated inside
   `try`/`catch` and the call must not error.
2. Output invariants. Each return is checked to have the expected Nelson class
   (from its `TYPE`) and, when statically known, the expected shape (scalar
   `[1 1]`, or the declared literal array dimensions).
3. Determinism. The builtin is called twice with the same input and the returns
   must be `isequaln`, as expected for a pure native function.

The scope depends on the signature, so that a correct binding always passes:
all-scalar functions get the full set; array functions with literal input
dimensions get a small deterministic array plus class/size/determinism checks;
opaque-handle constructors get a `uint64`-handle create smoke test (no
determinism check, since a new handle is returned on each call); opaque-input or
non-inferable array functions get a lighter, documented smoke test.
`'SmartTests'` is also accepted by `ngen.extension`.

```
ngen.gateway(FUNCTIONS, 'mymod', 'SmartTests', true);
```
