#include <sys/resource.h>

#include "platform.h"

namespace nx::plat {

// The line offsets and native-thread census are Windows diagnostics. Keep the
// platform contract complete while leaving those probes disabled on macOS.
uint64_t log_pos() { return 0; }
void native_threads_report(int ms) { (void)ms; }
void native_thread_note(int32_t host_tid, const char* what) {
  (void)host_tid;
  (void)what;
}

bool process_cpu_100ns(uint64_t& out) {
  rusage usage{};
  if (getrusage(RUSAGE_SELF, &usage) != 0) return false;
  out = (uint64_t(usage.ru_utime.tv_sec) + uint64_t(usage.ru_stime.tv_sec)) * 10'000'000ull
      + (uint64_t(usage.ru_utime.tv_usec) + uint64_t(usage.ru_stime.tv_usec)) * 10ull;
  return true;
}

}  // namespace nx::plat
