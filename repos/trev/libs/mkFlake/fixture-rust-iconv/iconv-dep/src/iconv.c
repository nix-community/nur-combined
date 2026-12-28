#include <iconv.h>

int converts_utf16(void) {
  iconv_t descriptor = iconv_open("UTF-8", "UTF-16");
  return descriptor != (iconv_t)-1 && iconv_close(descriptor) == 0;
}
