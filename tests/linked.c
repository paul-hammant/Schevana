// linked: a C program that has Schaeme linked in. It says what is wrong, and
// how many of its checks passed.
#include <stdio.h>
#include <string.h>

// What the library has, and Aether's own for the strings it answers with.
void *aether_scheme_open(void);
const void *aether_scheme_eval(void *scheme, const char *text);
const char *aether_string_data(const void *s);
size_t aether_string_length(const void *s);
void aether_scheme_string_release(const void *s);

static int passed, failed;

static void gives(void *scheme, const char *text, const char *wanted) {
    const void *s = aether_scheme_eval(scheme, text);
    size_t n = aether_string_length(s);
    if (n == strlen(wanted) && !memcmp(aether_string_data(s), wanted, n)) passed++;
    else {
        failed++;
        printf("FAIL %s\n  gives  %.*s\n  not    %s\n", text, (int)n, aether_string_data(s), wanted);
    }
    aether_scheme_string_release(s);
}

static long pages(void) {
    long all = 0, here = 0;
    FILE *f = fopen("/proc/self/statm", "r");
    if (f) { if (fscanf(f, "%ld %ld", &all, &here) != 2) here = 0; fclose(f); }
    return here;
}

int main(void) {
    void *one = aether_scheme_open(), *other = aether_scheme_open();
    gives(one, "(let loop ([n 25] [a 1]) (if (= n 0) a (loop (- n 1) (* a n))))",
          "15511210043330985984000000");
    gives(one, "(map (lambda (x) (/ x 3)) '(1 2 3))", "(1/3 2/3 1)");
    // Scheme's own names may be defined anew, which lasts, but not assigned
    gives(other, "(define cdr (lambda (x) (list x 'mine))) (cdr 1)", "(1 mine)");
    gives(other, "(set! cadr 1)", "error: attempt to assign read-only variable cadr");
    for (int i = 0; i < 300; i++)
        gives(other, "(let loop ([i 0] [a '()]) (if (< i 400) (loop (+ i 1) (cons i a)) (length a)))", "400");
    gives(other, "(cdr 1)", "(1 mine)");
    gives(other, "(cadr '(1 2))", "2");
    gives(one, "(cadr '(1 2))", "2");
    // what is defined stays, and only there
    gives(one, "(define (twice x) (* 2 x)) (twice 4)", "8");
    gives(one, "(twice 21)", "42");
    gives(other, "(guard (e [#t 'no]) (twice 21))", "no");
    gives(one, "(display \"hello\") 7", "hello\n7");
    // what goes wrong is told, and is not the end of it
    gives(one, "(car 5)", "error: car: 5 is not a pair");
    gives(one, "(let loop () (loop))", "error: stopped: it ran for too long");
    gives(one, "(twice 3)", "6");
    // it takes no more room the thousandth time than the hundredth
    for (int i = 0; i < 100; i++) gives(one, "(twice 21)", "42");
    long before = pages();
    for (int i = 0; i < 5000; i++) gives(one, "(twice 21)", "42");
    long more = pages() - before;
    if (more < 250) passed++; else { failed++; printf("FAIL it grew by %ld pages\n", more); }
    printf("%d passing%s\n", passed, failed ? ", and some failing" : "");
    return failed != 0;
}
