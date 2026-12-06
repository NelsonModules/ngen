/* mathutils.h - a tiny sample C header for the ngen.fromheader demo.
 *
 * These are ordinary by-value C prototypes (scalars in, scalar returned),
 * documented with Doxygen doc-comments. ngen.fromheader reads them into a
 * DRAFT descriptor: it infers TYPE from the C types, sets MODE CONFIDENTLY from
 * the @param[in]/@param[out] directions (no TODO), and captures the @brief /
 * @param / @return descriptions so the result is a CLEAN, help-ready binding.
 */
#ifndef MATHUTILS_H
#define MATHUTILS_H

/**
 * @brief Add two integers and return the sum.
 * @param[in] a the first addend
 * @param[in] b the second addend
 * @return the integer sum a + b
 */
int mathutils_add(int a, int b);

/**
 * @brief Scale a value by a factor and return the product.
 * @param[in] value the value to scale
 * @param[in] factor the scale factor
 * @return the product value * factor
 */
double mathutils_scale(double value, double factor);

#endif /* MATHUTILS_H */
