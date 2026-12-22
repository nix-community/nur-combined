#include <stdio.h>
FILE *popen(const char *c, const char *m);
int pclose(FILE *f);
int system(const char *c);
// Zig 0.17 hides siginfo_t in its wasm-wasi-musl headers, but sys/wait.h still declares waitid.
typedef struct siginfo siginfo_t;
