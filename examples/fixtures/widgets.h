/* widgets.h - deliberately AMBIGUOUS C prototypes for the ngen directives demo.
 *
 * A C header does not encode input/output intent, array sizes, or what a
 * library alias means, so ngen.fromheader reads this as a DRAFT full of TODO
 * markers. examples/fixtures/widgets.directives.json resolves every one of them
 * declaratively (the SWIG '.i' workflow), so a second run binds it CLEAN.
 */
#ifndef WIDGETS_H
#define WIDGETS_H

/* Write a + b through the pointer. 'out' is the classic ambiguous 'T* out'
 * (input, output, or in-out - the header cannot say). */
void widget_add(double a, double b, double* out);

/* Scale x[n] in place by factor. 'x' is a non-const pointer (in-out?), 'n' is a
 * size driver, and 'real_t' is a library alias with no typedef in this header. */
void widget_scale(real_t* x, int n, real_t factor);

/* A plain platform-width return ('long' defaults with a width TODO). */
long widget_count(void);

/* An internal helper the binding should not expose. */
void widget_debug_dump(int level);

#endif /* WIDGETS_H */
