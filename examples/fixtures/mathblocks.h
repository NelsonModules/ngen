/* mathblocks.h - scalar C functions turned into nflow blocks by ngen.cblocks.
 *
 * The two by-value scalar maps become draggable blocks; the pointer function
 * is not a scalar map, so ngen.cblocks skips it with a reason.
 */
#ifndef MATHBLOCKS_H
#define MATHBLOCKS_H

/** @brief Double the input */
double mb_double(double x);

/** @brief Add two inputs */
double mb_add(double a, double b);

/* Not a scalar-in / scalar-out map: skipped by ngen.cblocks. */
void mb_reset(int* state);

#endif /* MATHBLOCKS_H */
