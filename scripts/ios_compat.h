#ifndef IPOD_AIRPLAY_IOS_COMPAT_H
#define IPOD_AIRPLAY_IOS_COMPAT_H

#include <sys/socket.h>
#include <alloca.h>
#include <limits.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <sys/time.h>
#include <mach/mach_time.h>

static inline char *ios_realpath(const char *path, char *resolved_path) {
  if (!path)
    return NULL;
  if (resolved_path)
    return realpath(path, resolved_path);
  char buf[PATH_MAX];
  char *res = realpath(path, buf);
  return res ? strdup(res) : NULL;
}
#define realpath ios_realpath

#ifndef CLOCK_REALTIME
#define CLOCK_REALTIME 0
#endif
#ifndef CLOCK_MONOTONIC
#define CLOCK_MONOTONIC 1
#endif

static inline int ios_clock_gettime(int clk_id, struct timespec *tp) {
  if (clk_id == CLOCK_MONOTONIC) {
    static mach_timebase_info_data_t tb = {0, 0};
    if (tb.denom == 0)
      mach_timebase_info(&tb);
    uint64_t ns = mach_absolute_time() * tb.numer / tb.denom;
    tp->tv_sec = (time_t)(ns / 1000000000ULL);
    tp->tv_nsec = (long)(ns % 1000000000ULL);
    return 0;
  }
  struct timeval tv;
  if (gettimeofday(&tv, NULL) != 0)
    return -1;
  tp->tv_sec = tv.tv_sec;
  tp->tv_nsec = (long)tv.tv_usec * 1000L;
  return 0;
}

#define clock_gettime ios_clock_gettime

#endif
