/* What sch_guard asks of the thread it runs on, which Aether has no word for. */
#ifndef _GNU_SOURCE
#define _GNU_SOURCE
#endif
#include <stdint.h>
#include <time.h>

/* For how long this thread has had the processor, in ms. */
int64_t sch_thread_ms(void) {
    struct timespec at;
    if (clock_gettime(CLOCK_THREAD_CPUTIME_ID, &at) != 0) return 0;
    return (int64_t)at.tv_sec * 1000 + at.tv_nsec / 1000000;
}

/* Whether this thread has run a window's code; with 1, that it does. */
static _Thread_local int guarded;
int sch_thread_guarded(int now) {
    if (now) guarded = 1;
    return guarded;
}
