/* mathblocks.c - implementation of the scalar C functions bound by ngen.cblocks. */
#include "mathblocks.h"

double
mb_double(double x)
{
    return 2.0 * x;
}

double
mb_add(double a, double b)
{
    return a + b;
}

void
mb_reset(int* state)
{
    if (state) {
        *state = 0;
    }
}
