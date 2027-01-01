# Schaeme

A Scheme to put into an Aether program, for scripts that its people write. It is
all Aether, on the standard library alone.

```aether
import schaeme (*)

main() {
    me = new_turn()
    env = new_env(me, "/", null)
    builtins(me, env)
    give(me, env, "beep", 1, 1) callback |me: *Turn, args: ptr[]| {
        n = int_of(me, args[0] as *Val, "beep")
        if failed(me) { return null as *Val }
        for (i = 0; i < n; i++) { println("beep") }
        return nothing(me)
    }
    out = eval_text(me, env, "(let ([v (vector 1 2)]) (beep (vector-length v)) v)")
    println(if out.error != "" { out.error } else { show_val(out.value) })
}
```

What it is for, that calling out to a bigger Scheme isn't:

- **A script can't hold the program up.** It is a machine that is advanced so many
  steps at a time (`begin_text`, `advance`, `result_of`), so that one that never
  ends is stopped between any two, and many may take turns on one thread.
- **A script has what it is given.** A procedure of the program's is a line and a
  block. Environments nest, and a sealed one sees Scheme and what is shared with
  it (`nest`, `share`).
- **Its memory is its own.** What a script no longer reaches is freed, and the heap
  has a limit, by how much is in it and not only by how many. A copy of a value, and of a procedure, can go to another thread's.

## From C

It can be a shared library, for a program in C, or in what calls C, as Python does.
[c/scheme.ae](c/scheme.ae) makes one of two functions, which needs nothing else but
C's own library:

```bash
ae build lib/schaeme/c/scheme.ae --emit=lib --lib lib --export=scheme_open --export=scheme_eval -o libscheme.so
```

```c
void *s = aether_scheme_open();
const void *answer = aether_scheme_eval(s, "(define (twice x) (* 2 x)) (twice 21)");
printf("%.*s\n", (int)aether_string_length(answer), aether_string_data(answer));   // 42
aether_scheme_string_release(answer);
```

What is defined stays for the next call, what goes wrong is an answer that begins
with `error: `, and an endless text is stopped. [tests/linked.c](../../tests/linked.c)
is a whole program, and a check of this.

## What it has

[307 of the 334 names of R7RS-small](R7RS.md), and some of R6RS's and Chez's. It is
checked by [forms](forms/) that the oracle has Chez Scheme evaluate too, where what
the two write has to be the same; by [the standard's own examples](r7rs.scm); and by
giving each word and each procedure what is wrong for it, which may be an error but
not the end of the program that Schaeme is in.

| | |
|---|---|
| Calls | proper tail calls, `lambda` with a rest, `case-lambda`, internal `define`, named `let`, `let*`, `letrec`, `letrec*`, `do`, `case`, `cond` with `=>`, `when`, `unless` |
| Control | `call/cc` that may be entered again, `dynamic-wind`, `values` and what receives them, `make-parameter` and `parameterize`, `delay` and `force`, `eval`, `apply` |
| What goes wrong | `error`, `raise`, `raise-continuable`, `guard`, `with-exception-handler`, `assert`, and what an error says and of what |
| Ports | onto strings and bytevectors, to read from and to write to; `current-output-port` is the program's, or what `parameterize` says |
| Numbers | whole ones of any size and fractions, which are exact, and floats; `exact`, `gcd`, `exact-integer-sqrt`, `div`, the bits of whole ones, and all of these in radixes from 2 to 36 |
| Data | pairs that change, bytevectors, symbols, booleans, characters, strings by their letters, vectors, hashtables, records as R6RS has them and as R7RS does |
| Sameness | `eq?`, `eqv?` and `equal?`, each its own |
| Syntax | quasiquote, also in vectors; `syntax-rules`, by `define-syntax`, `let-syntax` and `letrec-syntax`, and hygienic: a macro's own `tmp` is never its user's, and its `if` is Scheme's whatever is bound where it is used |
| Macros by a procedure | `syntax-case` with fenders, `#'` and `` #` ``, `with-syntax`, `datum->syntax`, `generate-temporaries`, `identifier-syntax` and `make-variable-transformer`, as R6RS has them. A name on its own in a template is where the macro is; one of the procedure's own variables is said to be out of reach. A confined environment has none of these, and no `eval` |
| Written | `;`, `#\| \|#` and `#;`, `#\space` and `#\x3bb`, `#0=(a . #0#)`, `\|a name\|`, `[ ]` for `( )` |

## What it hasn't yet

- Complex numbers: `(sqrt -1)` is `+nan.0`.
- Libraries of one's own (`define-library`), and files.
- An end: what `scheme_open` or `new_turn` made, some 440 KB, is there until the
  program ends. So open one and keep it, and not one for each text.

And what it does another way: a hashtable takes `equal?`, `string=?`, `eqv?` or
`eq?` to tell its keys by, and no procedure of one's own; and a string that is
written in a program may be changed. Where Chez and R7RS differ it goes by R7RS:
a parameter's converter isn't asked again on the way out of `parameterize`,
`(force 5)` is 5, and `map` ends with the shortest list.

## What it keeps within bounds

A script is stopped between two steps, so no step may be long, or take all there
is. A number has at most 262,144 bits, some 79,000 digits, and one step makes no
more than half of what the heap has room for: the longest are half a second.

Data may have itself in it. `equal?` tells two such apart, what wants a list says
that one is circular, what is written has labels for it, and stops at a million letters. Forms, and
data that is read, written or sent to another thread, may be 2,000 deep.

## How fast it is

`(fib 25)`, a quarter of a million calls, takes some 55 ms, where Chez's own
interpreter takes 5 and its compiler half of one. It walks the forms as they are,
so that a script can be stopped anywhere and what it was doing be shown; but a
name remembers where it was found, a form what a macro made of it, and simple
calls of Scheme's own procedures are worked out where they stand.
