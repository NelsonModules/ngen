/* adder.h - the native library bound by the ngen.extension capstone demo.
 *
 * One clean by-value prototype so the generated binding needs no manual
 * confirmation: ngen wraps it straight into a builtin.
 */
#ifndef ADDER_H
#define ADDER_H

/* add two integers and return the sum */
int adder_add(int a, int b);

#endif /* ADDER_H */
