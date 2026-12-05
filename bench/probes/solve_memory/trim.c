#include <malloc.h>
#include <Rinternals.h>
SEXP do_trim(void) { return Rf_ScalarInteger(malloc_trim(0)); }
