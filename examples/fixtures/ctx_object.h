/* A minimal opaque-handle C API: a create / use / free "Ctx" object.
 * Ctx is an INCOMPLETE struct (a handle); the concrete struct lives in the .c.
 * ngen.extension 'ObjectApi' turns this flat API into a Nelson
 * 'classdef Ctx < handle' with RAII auto-free. */
typedef struct Ctx Ctx;
Ctx* ctx_create(int seed);   /* constructor: returns a handle, takes no handle */
int  ctx_get(Ctx* c);        /* method:      reads the object                  */
void ctx_set(Ctx* c, int v); /* method:      mutates the object                */
void ctx_destroy(Ctx* c);    /* destructor:  frees the handle (RAII)           */
