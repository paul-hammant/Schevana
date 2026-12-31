/* Two faults of a window's code as panics, which its guard catches: calls that
 * go too deep, as a call of itself without end does, and a read or a write
 * through a null pointer. Only the thread that windows run on has a guard, and
 * only while a window's code runs. */
#ifndef _GNU_SOURCE
#define _GNU_SOURCE
#endif
#include <stdint.h>

/* The Aether side: a panic that says which. It doesn't return. */
extern void sch_fell(int kind);

#if defined(__linux__) && defined(__x86_64__)
#include <pthread.h>
#include <signal.h>
#include <string.h>
#include <ucontext.h>

enum { A_NULL = 1, NO_STACK = 2 };

static _Thread_local int inside;      /* how many guards are open */
static _Thread_local uintptr_t low;   /* how far down their stack goes */

__attribute__((noreturn, used)) void sch_guard_lands(int kind) {
    sch_fell(kind);
    __builtin_unreachable();
}

/* ---- the stack
 *
 * With -fsplit-stack a function begins by looking whether the stack is past
 * what is kept in %fs:0x70, and if so calls __morestack, for more. Here there is
 * no more: it is a panic. That is as good as a function that begins with one,
 * with nothing half done, which can't be said of the place where a stack really
 * ends: that is mostly within malloc. A thread that has set nothing there has 0,
 * and no end. */
static void ends_at(uintptr_t end) { __asm__ volatile("movq %0, %%fs:0x70" : : "r"(end)); }
__asm__(".text\n.globl __morestack\n.type __morestack,@function\n"
        "__morestack:\n"
        "\tmovq $0, %fs:0x70\n"       /* the panic has all there is */
        "\tandq $-16, %rsp\n\tmovl $2, %edi\n\tcall sch_guard_lands\n"
        ".size __morestack,.-__morestack\n");

/* The linker is told as well, and has a thread begin by GCC's own part of this,
 * which would come with a __morestack of its own. A thread has nothing to begin
 * with here. */
extern int __real_pthread_create(pthread_t *, const pthread_attr_t *, void *(*)(void *), void *);
int __wrap_pthread_create(pthread_t *t, const pthread_attr_t *how, void *(*run)(void *), void *with) {
    return __real_pthread_create(t, how, run, with);
}

/* How much a window's code has: before 0.1053.0, what holds on to things takes
 * Aether longer to call the deeper it is: a quarter of a second for this much where each call has a
 * few strings, and many seconds for the usual 8 MB. */
#define ENOUGH (1024 * 1024)

/* ---- null pointers
 *
 * The system tells of one by a signal, whose handler has the code go on in
 * sch_guard_lands, as if it had called that where it was. Nothing else is made a
 * panic: another address is that of memory gone wrong, and a library, or Aether's
 * runtime, may hold a lock or be half done with something. The program ends by
 * those, as before. */

/* How near to 0 an address is a field's of a null pointer. */
#define NEAR_NULL 65536
/* The program's own code is linked before this file, and Aether's runtime after
 * it, which begins() sees to. */
extern char __executable_start[];
extern void aether_panic(const char *reason);
static int is_ours(uintptr_t at) {
    return at >= (uintptr_t)__executable_start && at < (uintptr_t)sch_guard_lands;
}

static void heard(int sig, siginfo_t *info, void *context) {
    greg_t *was = ((ucontext_t *)context)->uc_mcontext.gregs;
    uintptr_t pc = (uintptr_t)was[REG_RIP];
    /* (an address that can't be one at all is told of as 0, by another code) */
    int told = info->si_code == SEGV_MAPERR || info->si_code == SEGV_ACCERR;
    /* (a call through a null pointer has no code to be in) */
    if (inside > 0 && told && (uintptr_t)info->si_addr < NEAR_NULL && (is_ours(pc) || pc < NEAR_NULL)) {
        /* below what a function may use without saying so, and as at a call */
        uintptr_t sp = (((uintptr_t)was[REG_RSP] - 256) & ~(uintptr_t)15) - 8;
        *(uintptr_t *)sp = 0;
        was[REG_RSP] = (greg_t)sp;
        was[REG_RDI] = A_NULL;
        was[REG_RIP] = (greg_t)(uintptr_t)sch_guard_lands;
        return;
    }
    /* as it would have been: the same again, and nobody hears it */
    signal(sig, SIG_DFL);
}

static void begins(void) {
    static int begun;
    struct sigaction how;
    if (begun) return;
    begun = 1;
    /* (or there is no telling whose code it is) */
    if ((uintptr_t)sch_fell >= (uintptr_t)sch_guard_lands ||
        (uintptr_t)aether_panic <= (uintptr_t)sch_guard_lands) return;
    memset(&how, 0, sizeof how);
    how.sa_sigaction = heard;
    how.sa_flags = SA_SIGINFO | SA_NODEFER;
    sigemptyset(&how.sa_mask);
    sigaction(SIGSEGV, &how, NULL);
}

/* How many guards were open before this one, which closes to so many. */
int sch_guard_opens(void) {
    begins();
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
/* Elsewhere either ends the program, as it did. */
static _Thread_local int inside;
int sch_guard_opens(void) { return inside++; }
void sch_guard_closes(int were) { inside = were; }
#endif
