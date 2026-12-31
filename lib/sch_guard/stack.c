/* Calls that go too deep, as a call of itself without end does, as a panic, which
 * a window's guard catches. Aether's own --stack-check leaves the bodies of
 * closures out, and those are most of what a window does. Only the thread that
 * windows run on has a guard, and only while a window's code runs. */
#include <stdint.h>

static _Thread_local int inside;      /* how many guards are open */

#if defined(__linux__) && defined(__x86_64__)
#include <pthread.h>

/* The Aether side: the panic. It doesn't return. */
extern void sch_fell(void);

static _Thread_local uintptr_t low;   /* how far down their stack goes */

__attribute__((noreturn, used)) void sch_guard_lands(void) {
    sch_fell();
    __builtin_unreachable();
}

/* With -fsplit-stack a function begins by looking whether the stack is past
 * what is kept in %fs:0x70, and if so calls __morestack, for more. Here there is
 * no more: it is a panic. That is as good as a function that begins with one,
 * with nothing half done, which can't be said of the place where a stack really
 * ends: that is mostly within malloc. A thread that has set nothing there has 0,
 * and no end. */
static void ends_at(uintptr_t end) { __asm__ volatile("movq %0, %%fs:0x70" : : "r"(end)); }
__asm__(".text\n.globl __morestack\n.type __morestack,@function\n"
        "__morestack:\n"
        "\tmovq $0, %fs:0x70\n"       /* the panic has all there is */
        "\tandq $-16, %rsp\n\tcall sch_guard_lands\n"
        ".size __morestack,.-__morestack\n");

/* The linker is told as well, and has a thread begin by GCC's own part of this,
 * which would come with a __morestack of its own. A thread has nothing to begin
 * with here. */
extern int __real_pthread_create(pthread_t *, const pthread_attr_t *, void *(*)(void *), void *);
int __wrap_pthread_create(pthread_t *t, const pthread_attr_t *how, void *(*run)(void *), void *with) {
    return __real_pthread_create(t, how, run, with);
}

/* How much a window's code has: some thousands of calls. */
#define ENOUGH (1024 * 1024)

/* How many guards were open before this one, which closes to so many. */
int sch_guard_opens(void) {
    if (inside == 0) {
        low = (uintptr_t)__builtin_frame_address(0) - ENOUGH;
        ends_at(low);
    }
    return inside++;
}
void sch_guard_closes(int were) {
    inside = were;
    ends_at(were > 0 ? low : 0);
}
#else
/* Elsewhere it ends the program. */
int sch_guard_opens(void) { return inside++; }
void sch_guard_closes(int were) { inside = were; }
#endif
