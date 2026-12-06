/* adder.c - the implementation of the tiny native library adder.h declares.
 * The extension demo compiles this into a static library and links it into a
 * generated Nelson builtin module.
 */
#include "adder.h"

int adder_add(int a, int b)
{
    return a + b;
}
