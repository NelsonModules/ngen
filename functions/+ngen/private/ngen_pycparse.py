#==============================================================================
# Copyright (c) 2016-present Allan CORNET (Nelson)
#==============================================================================
# This file is part of the ngen module for Nelson.
#==============================================================================
# LICENCE_BLOCK_BEGIN
# SPDX-License-Identifier: LGPL-3.0-or-later
# LICENCE_BLOCK_END
#==============================================================================
# ngen_pycparse.py - full-fidelity C prototype extraction for ngen.fromheader.
# Reads a directive-free C source and writes a JSON description of every function
# prototype (name, return {base,ptr,const,kind}, params), the typedef map, and
# the struct/union/enum declarations, for the ngen.fromheader python backend.
# Input paths are injected by pyrunfile as globals ngen_src / ngen_out (a fallback
# reads sys.argv[1:3]); all Python stays in this bundled file (ngen imports nothing).
import json

def _array_dim(node):
    # A compile-time integer array size (as an int), or None for an unspecified
    # '[]' or a non-constant / expression size. Only decimal integer constants
    # are recognized; anything else stays None (the .m side treats it as a
    # non-constant array size and keeps the field out of scope).
    import pycparser.c_ast as c_ast
    d = getattr(node, 'dim', None)
    if isinstance(d, c_ast.Constant) and getattr(d, 'type', None) == 'int':
        try:
            return int(d.value, 0)
        except Exception:
            return None
    return None

def _describe(node):
    import pycparser.c_ast as c_ast
    ptr = 0
    const = False
    kind = 'plain'
    dims = []
    n = node
    while True:
        if isinstance(n, c_ast.PtrDecl):
            ptr += 1
            n = n.type
        elif isinstance(n, c_ast.ArrayDecl):
            # An array declarator adds one indirection level (kept for the
            # historical param behavior) and records its size for struct-field
            # array binding.
            ptr += 1
            dims.append(_array_dim(n))
            n = n.type
        elif isinstance(n, c_ast.TypeDecl):
            quals = n.quals or []
            if 'const' in quals:
                const = True
            inner = n.type
            if isinstance(inner, c_ast.IdentifierType):
                return {'base': ' '.join(inner.names), 'ptr': ptr, 'const': const, 'kind': kind, 'dims': dims}
            if isinstance(inner, c_ast.Struct):
                return {'base': 'struct ' + (inner.name or ''), 'ptr': ptr, 'const': const, 'kind': 'struct', 'dims': dims}
            if isinstance(inner, c_ast.Union):
                return {'base': 'union ' + (inner.name or ''), 'ptr': ptr, 'const': const, 'kind': 'union', 'dims': dims}
            if isinstance(inner, c_ast.Enum):
                return {'base': 'enum ' + (inner.name or ''), 'ptr': ptr, 'const': const, 'kind': 'enum', 'dims': dims}
            return {'base': type(inner).__name__, 'ptr': ptr, 'const': const, 'kind': 'unknown', 'dims': dims}
        elif isinstance(n, c_ast.FuncDecl):
            return {'base': 'void', 'ptr': ptr, 'const': const, 'kind': 'funcptr', 'dims': dims}
        else:
            return {'base': type(n).__name__, 'ptr': ptr, 'const': const, 'kind': 'unknown', 'dims': dims}

def _struct_fields(struct_node):
    import pycparser.c_ast as c_ast
    fields = []
    if struct_node.decls:
        for m in struct_node.decls:
            fields.append({'name': m.name or '', 'type': _describe(m.type)})
    return fields

def _record_from_typedef(tdtype, records):
    import pycparser.c_ast as c_ast
    n = tdtype
    while isinstance(n, (c_ast.PtrDecl, c_ast.ArrayDecl)):
        n = n.type
    if isinstance(n, c_ast.TypeDecl):
        inner = n.type
        if isinstance(inner, c_ast.Struct) and inner.decls:
            records.append({'kind': 'struct', 'name': inner.name or '', 'fields': _struct_fields(inner)})
        elif isinstance(inner, c_ast.Union) and inner.decls:
            records.append({'kind': 'union', 'name': inner.name or '', 'fields': _struct_fields(inner)})

def _fail(out_path, msg):
    try:
        with open(out_path, 'w') as f:
            json.dump({'ok': False, 'error': str(msg)}, f)
    except Exception:
        pass

def _process(src_path, out_path):
    try:
        import pycparser
        from pycparser import c_ast
    except Exception as ex:
        _fail(out_path, 'pycparser not importable: %s' % ex)
        return
    try:
        with open(src_path, 'r') as f:
            src = f.read()
        ast = pycparser.CParser().parse(src, filename=src_path)
    except Exception as ex:
        _fail(out_path, 'parse error: %s' % ex)
        return
    functions = []
    typedefs = {}
    records = []
    enums = []
    for ext in ast.ext:
        if isinstance(ext, c_ast.Typedef):
            typedefs[ext.name] = _describe(ext.type)
            _record_from_typedef(ext.type, records)
        elif isinstance(ext, c_ast.Decl):
            t = ext.type
            if isinstance(t, c_ast.FuncDecl):
                ret = _describe(t.type)
                params = []
                if t.args is not None:
                    for p in t.args.params:
                        if isinstance(p, c_ast.EllipsisParam):
                            params.append({'name': '', 'type': {'base': '...', 'ptr': 0, 'const': False, 'kind': 'variadic'}})
                        else:
                            params.append({'name': p.name or '', 'type': _describe(p.type)})
                functions.append({'name': ext.name, 'ret': ret, 'params': params})
            elif isinstance(t, c_ast.Struct):
                records.append({'kind': 'struct', 'name': t.name or '', 'fields': _struct_fields(t)})
            elif isinstance(t, c_ast.Union):
                records.append({'kind': 'union', 'name': t.name or '', 'fields': _struct_fields(t)})
            elif isinstance(t, c_ast.Enum):
                vals = [e.name for e in t.values.enumerators] if t.values else []
                enums.append({'name': t.name or '', 'constants': vals})
    out = {'ok': True, 'functions': functions, 'typedefs': typedefs, 'records': records, 'enums': enums}
    with open(out_path, 'w') as f:
        json.dump(out, f, indent=1)

def _entry():
    g = globals()
    src_path = g.get('ngen_src', None)
    out_path = g.get('ngen_out', None)
    if not src_path or not out_path:
        import sys
        if len(sys.argv) >= 3:
            src_path, out_path = sys.argv[1], sys.argv[2]
    if src_path and out_path:
        _process(src_path, out_path)

_entry()
