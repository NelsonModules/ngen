#==============================================================================
# Copyright (c) 2016-present Allan CORNET (Nelson)
#==============================================================================
# This file is part of the ngen module for Nelson.
#==============================================================================
# LICENCE_BLOCK_BEGIN
# SPDX-License-Identifier: LGPL-3.0-or-later
# LICENCE_BLOCK_END
#==============================================================================
# ngen_cppparse.py - C++ class extraction for ngen.cppclass, built on
# clang.cindex (the libclang python binding). Reads a C++ header and writes a
# JSON description of every public class/struct definition it contains: name,
# namespace, public constructors (params), public non-static methods (name,
# params, return type, const, is-overloaded), and destructor presence.
#
# Type spellings are emitted verbatim (e.g. 'int', 'double', 'const char *',
# 'std::string', 'Widget &'); the ngen .m side maps them onto the ngen TYPE
# vocabulary through the existing type table and marks any method whose params
# or return cannot be bound as a scalar as UNBINDABLE (skipped with a reason).
# All Python stays in this bundled file (ngen imports nothing of its own here).
#
# Input paths are injected by pyrunfile as globals ngen_src / ngen_out (a
# fallback reads sys.argv[1:3]); ngen_args (optional) is a JSON list of extra
# clang command-line arguments (e.g. -I include dirs).
import json


def _fail(out_path, msg):
    try:
        with open(out_path, 'w') as f:
            json.dump({'ok': False, 'error': str(msg)}, f)
    except Exception:
        pass


def _namespace_of(cursor):
    # Walk the semantic parents to build a '::'-joined namespace path.
    import clang.cindex as ci
    parts = []
    p = cursor.semantic_parent
    while p is not None and p.kind != ci.CursorKind.TRANSLATION_UNIT:
        if p.kind == ci.CursorKind.NAMESPACE and p.spelling:
            parts.append(p.spelling)
        p = p.semantic_parent
    parts.reverse()
    return '::'.join(parts)


def _params_of(cursor):
    import clang.cindex as ci
    params = []
    for a in cursor.get_arguments():
        params.append({'name': a.spelling or '', 'type': a.type.spelling})
    return params


def _public_methods_of(cursor):
    # The public, non-static methods DECLARED on one class cursor, in the shape
    # the ngen .m side consumes (name, return, params, const, virtual, operator).
    import clang.cindex as ci
    out = []
    for m in cursor.get_children():
        if m.kind != ci.CursorKind.CXX_METHOD:
            continue
        if m.is_static_method():
            continue
        if m.access_specifier != ci.AccessSpecifier.PUBLIC:
            continue
        name = m.spelling
        out.append({
            'name': name,
            'ret': m.result_type.spelling,
            'params': _params_of(m),
            'const': bool(m.is_const_method()),
            'virtual': bool(m.is_virtual_method()),
            'operator': bool(name.startswith('operator')),
        })
    return out


def _is_virtual_base(base_cursor):
    # A CXX_BASE_SPECIFIER's 'virtual' keyword is not exposed uniformly across
    # libclang python bindings; use Cursor.is_virtual_base() when present, else
    # scan the specifier's own tokens (e.g. 'public virtual Foo') for 'virtual'.
    fn = getattr(base_cursor, 'is_virtual_base', None)
    if callable(fn):
        try:
            return bool(fn())
        except Exception:
            pass
    try:
        for t in base_cursor.get_tokens():
            if t.spelling == 'virtual':
                return True
    except Exception:
        pass
    return False


def _base_binding(cursor):
    # Resolve the SINGLE-public-non-virtual-inheritance chain of CURSOR and return
    # (inherited_methods, base_names, base_error). Multiple inheritance, a virtual
    # base and a non-public base are rejected (base_error set, no methods).
    import clang.cindex as ci
    bases = [c for c in cursor.get_children()
             if c.kind == ci.CursorKind.CXX_BASE_SPECIFIER]
    if not bases:
        return [], [], ''
    if len(bases) > 1:
        return [], [], 'multiple inheritance is not supported (only a single public base)'
    b = bases[0]
    if b.access_specifier != ci.AccessSpecifier.PUBLIC:
        return [], [], 'non-public base class is not supported (only a public base)'
    if _is_virtual_base(b):
        return [], [], 'virtual base class is not supported (only non-virtual single inheritance)'
    base_decl = b.type.get_declaration()
    if base_decl is None or not base_decl.spelling:
        return [], [], 'base class definition is not visible in the parsed header'
    # Walk the chain: gather each level's public methods, then recurse into that
    # level's own base while it too is a single public non-virtual base. A method
    # whose name is already bound at a shallower (more-derived) level is HIDDEN by
    # C++ name lookup, so it is not gathered again.
    inherited = []
    base_names = []
    seen = set()
    node = base_decl
    while node is not None and node.spelling:
        base_names.append(node.spelling)
        for m in _public_methods_of(node):
            if m['name'] in seen:
                continue
            seen.add(m['name'])
            inherited.append(m)
        nbases = [c for c in node.get_children()
                  if c.kind == ci.CursorKind.CXX_BASE_SPECIFIER]
        if len(nbases) != 1:
            break
        nb = nbases[0]
        if nb.access_specifier != ci.AccessSpecifier.PUBLIC or _is_virtual_base(nb):
            break
        node = nb.type.get_declaration()
    return inherited, base_names, ''


def _class_info(cursor):
    import clang.cindex as ci
    info = {
        'name': cursor.spelling,
        'namespace': _namespace_of(cursor),
        'ctors': [],
        'methods': [],
        'has_destructor': False,
        'dtor_public': False,
        'bases': [],
        'base_error': '',
        'inherited_methods': [],
    }
    # Base-class (single public non-virtual inheritance) resolution.
    inherited, base_names, base_error = _base_binding(cursor)
    info['bases'] = base_names
    info['base_error'] = base_error
    # An inherited method HIDDEN by a same-named method declared on the derived
    # class is dropped (C++ name hiding): the derived declaration wins.
    own_names = set(m.spelling for m in cursor.get_children()
                    if m.kind == ci.CursorKind.CXX_METHOD and not m.is_static_method())
    info['inherited_methods'] = [m for m in inherited if m['name'] not in own_names]

    # Count method names (own + surviving inherited) so overloads can be flagged.
    method_names = {}
    for m in cursor.get_children():
        if m.kind == ci.CursorKind.CXX_METHOD and not m.is_static_method():
            method_names[m.spelling] = method_names.get(m.spelling, 0) + 1
    for m in info['inherited_methods']:
        method_names[m['name']] = method_names.get(m['name'], 0) + 1

    for m in cursor.get_children():
        access = m.access_specifier
        is_public = (access == ci.AccessSpecifier.PUBLIC)
        if m.kind == ci.CursorKind.CONSTRUCTOR:
            if not is_public:
                continue
            # Skip the implicit copy / move constructors (a class ref by value).
            info['ctors'].append({'params': _params_of(m)})
        elif m.kind == ci.CursorKind.DESTRUCTOR:
            info['has_destructor'] = True
            info['dtor_public'] = is_public
        elif m.kind == ci.CursorKind.CXX_METHOD:
            if m.is_static_method():
                # Static methods have no 'this'; out of the MVP scope.
                continue
            if not is_public:
                continue
            name = m.spelling
            is_operator = name.startswith('operator')
            info['methods'].append({
                'name': name,
                'ret': m.result_type.spelling,
                'params': _params_of(m),
                'const': bool(m.is_const_method()),
                'virtual': bool(m.is_virtual_method()),
                'operator': bool(is_operator),
                'overloaded': method_names.get(name, 0) > 1,
                'inherited': False,
            })
    # Bind the surviving inherited methods too, flagged so the report can show
    # their origin. They are called through the DERIVED pointer in the shim.
    for m in info['inherited_methods']:
        name = m['name']
        info['methods'].append({
            'name': name,
            'ret': m['ret'],
            'params': m['params'],
            'const': m['const'],
            'virtual': m['virtual'],
            'operator': m['operator'],
            'overloaded': method_names.get(name, 0) > 1,
            'inherited': True,
        })
    return info


def _collect(tu_cursor, src_path, records):
    import clang.cindex as ci
    for c in tu_cursor.get_children():
        # Only definitions that live in the parsed header (skip system headers).
        if c.kind in (ci.CursorKind.CLASS_DECL, ci.CursorKind.STRUCT_DECL):
            if not c.is_definition():
                continue
            if c.location.file is None:
                continue
            try:
                same = (str(c.location.file) == src_path)
            except Exception:
                same = True
            if not same:
                continue
            if not c.spelling:
                continue
            records.append(_class_info(c))
        elif c.kind == ci.CursorKind.NAMESPACE:
            _collect(c, src_path, records)


def _process(src_path, out_path, extra_args):
    try:
        import clang.cindex as ci
    except Exception as ex:
        _fail(out_path, 'clang.cindex not importable: %s' % ex)
        return
    # -x c++ forces C++ parsing; the MSVC-STL guard define keeps a header that
    # includes the platform STL from aborting the parse when the bundled libclang
    # is older than the STL's expected Clang (the offending methods are skipped as
    # unbindable anyway, but the class must still parse).
    args = ['-x', 'c++', '-std=c++17', '-D_ALLOW_COMPILER_AND_STL_VERSION_MISMATCH']
    if extra_args:
        args.extend(extra_args)
    try:
        index = ci.Index.create()
    except Exception as ex:
        _fail(out_path, 'libclang native library not loadable: %s' % ex)
        return
    try:
        tu = index.parse(src_path, args=args,
                         options=ci.TranslationUnit.PARSE_SKIP_FUNCTION_BODIES)
    except Exception as ex:
        _fail(out_path, 'clang parse error: %s' % ex)
        return
    # Fatal diagnostics abort the bind; non-fatal ones are reported as warnings.
    diagnostics = []
    fatal = False
    for d in tu.diagnostics:
        diagnostics.append(d.spelling)
        if d.severity >= ci.Diagnostic.Fatal:
            fatal = True
    if fatal:
        _fail(out_path, 'fatal clang diagnostics: ' + ' | '.join(diagnostics))
        return
    records = []
    try:
        _collect(tu.cursor, src_path, records)
    except Exception as ex:
        _fail(out_path, 'AST walk error: %s' % ex)
        return
    out = {'ok': True, 'classes': records, 'diagnostics': diagnostics}
    with open(out_path, 'w') as f:
        json.dump(out, f, indent=1)


def _entry():
    g = globals()
    src_path = g.get('ngen_src', None)
    out_path = g.get('ngen_out', None)
    extra_args = None
    raw_args = g.get('ngen_args', None)
    if src_path is None or out_path is None:
        import sys
        if len(sys.argv) >= 3:
            src_path, out_path = sys.argv[1], sys.argv[2]
            if len(sys.argv) >= 4:
                raw_args = sys.argv[3]
    if raw_args:
        try:
            extra_args = json.loads(raw_args)
        except Exception:
            extra_args = None
    if src_path and out_path:
        _process(src_path, out_path, extra_args)


_entry()
