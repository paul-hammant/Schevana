# What of R7RS-small Schaeme has

R7RS-small is the standard for a small Scheme, in fifteen libraries (and one of
what R5RS had, which isn't counted here). Of the 334 names in them Schaeme has 307.
`tests/unit/spec_r7rs.ae` holds this page to what is there, name by name, and
Schaeme to [the standard's own examples](r7rs.scm), as text says what each gives.

| Library | Names | Has |
|---|---|---|
| `(scheme base)` | 237 | 235 |
| `(scheme case-lambda)` | 1 | 1 |
| `(scheme char)` | 22 | 22 |
| `(scheme complex)` | 6 | 0 |
| `(scheme cxr)` | 24 | 24 |
| `(scheme eval)` | 2 | 2 |
| `(scheme file)` | 10 | 0 |
| `(scheme inexact)` | 12 | 12 |
| `(scheme lazy)` | 5 | 5 |
| `(scheme load)` | 1 | 0 |
| `(scheme process-context)` | 5 | 0 |
| `(scheme read)` | 1 | 1 |
| `(scheme repl)` | 1 | 1 |
| `(scheme time)` | 3 | 0 |
| `(scheme write)` | 4 | 4 |

## What it hasn't, and why

- **Files, `load` and `include`, the clock, `exit` and the environment's
  variables** are the program's that a script runs in, to give or not to: with a
  line each, as [the README](README.md) shows. A script can't get at them by
  itself.
- **Complex numbers.** `(scheme complex)` may be left out by the standard.
  `(sqrt -1)` is `+nan.0`.
- **`define-library`**, and in `import` the forms `prefix` and `rename`. `import`
  of what is here is taken at any place, and does nothing: all of it is there
  without.

## Where it isn't quite the standard's

- `#!fold-case` and `#!no-fold-case` aren't known.
- Text is in Unicode, but only Latin-1, Greek and Cyrillic letters have a case.
- `string-set!` takes as long as the text is.
- `equal-hash`, records with a `fields` clause, `[ ]` and what else is R6RS's or
  Chez's is there besides.

## Every name

### (scheme base)

Has: `*` `+` `-` `/` `<` `<=` `=` `>` `>=` `_` `=>` `...` `abs` `and` `append`
`apply` `assoc` `assq` `assv` `begin` `binary-port?` `boolean=?` `boolean?`
`bytevector` `bytevector-append` `bytevector-copy` `bytevector-copy!`
`bytevector-length` `bytevector-u8-ref` `bytevector-u8-set!` `bytevector?`
`caar` `cadr` `call-with-current-continuation` `call-with-port`
`call-with-values` `call/cc` `car` `case` `cdar` `cddr` `cdr` `ceiling`
`char->integer` `char-ready?` `char<=?` `char<?` `char=?` `char>=?` `char>?`
`char?` `close-input-port` `close-output-port` `close-port` `complex?` `cond`
`cond-expand` `cons` `current-error-port` `current-input-port`
`current-output-port` `define` `define-record-type` `define-syntax`
`define-values` `denominator` `do` `dynamic-wind` `else` `eof-object`
`eof-object?` `eq?` `equal?` `eqv?` `error` `error-object-irritants`
`error-object-message` `error-object?` `even?` `exact` `exact-integer-sqrt`
`exact-integer?` `exact?` `expt` `features` `file-error?` `floor`
`floor-quotient` `floor-remainder` `floor/` `flush-output-port` `for-each` `gcd`
`get-output-bytevector` `get-output-string` `guard` `if` `inexact` `inexact?`
`input-port-open?` `input-port?` `integer->char` `integer?` `lambda` `lcm`
`length` `let` `let*` `let*-values` `let-syntax` `let-values` `letrec` `letrec*`
`letrec-syntax` `list` `list->string` `list->vector` `list-copy` `list-ref`
`list-set!` `list-tail` `list?` `make-bytevector` `make-list` `make-parameter`
`make-string` `make-vector` `map` `max` `member` `memq` `memv` `min` `modulo`
`negative?` `newline` `not` `null?` `number->string` `number?` `numerator`
`odd?` `open-input-bytevector` `open-input-string` `open-output-bytevector`
`open-output-string` `or` `output-port-open?` `output-port?` `pair?`
`parameterize` `peek-char` `peek-u8` `positive?` `procedure?` `quasiquote`
`quote` `quotient` `raise` `raise-continuable` `rational?` `rationalize`
`read-bytevector` `read-bytevector!` `read-char` `read-error?` `read-line`
`read-string` `read-u8` `real?` `remainder` `reverse` `round` `set!` `set-car!`
`set-cdr!` `square` `string` `string->list` `string->number` `string->symbol`
`string->utf8` `string->vector` `string-append` `string-copy` `string-copy!`
`string-fill!` `string-for-each` `string-length` `string-map` `string-ref`
`string-set!` `string<=?` `string<?` `string=?` `string>=?` `string>?` `string?`
`substring` `symbol->string` `symbol=?` `symbol?` `syntax-error` `syntax-rules`
`textual-port?` `truncate` `truncate-quotient` `truncate-remainder` `truncate/`
`u8-ready?` `unless` `unquote` `unquote-splicing` `utf8->string` `values`
`vector` `vector->list` `vector->string` `vector-append` `vector-copy`
`vector-copy!` `vector-fill!` `vector-for-each` `vector-length` `vector-map`
`vector-ref` `vector-set!` `vector?` `when` `with-exception-handler`
`write-bytevector` `write-char` `write-string` `write-u8` `zero?`

Hasn't: `include` `include-ci`

### (scheme case-lambda)

Has: `case-lambda`

### (scheme char)

Has: `char-alphabetic?` `char-ci<=?` `char-ci<?` `char-ci=?` `char-ci>=?`
`char-ci>?` `char-downcase` `char-foldcase` `char-lower-case?` `char-numeric?`
`char-upcase` `char-upper-case?` `char-whitespace?` `digit-value` `string-ci<=?`
`string-ci<?` `string-ci=?` `string-ci>=?` `string-ci>?` `string-downcase`
`string-foldcase` `string-upcase`

### (scheme complex)

Hasn't: `angle` `imag-part` `magnitude` `make-polar` `make-rectangular`
`real-part`

### (scheme cxr)

Has: `caaar` `caadr` `cadar` `caddr` `cdaar` `cdadr` `cddar` `cdddr` `caaaar`
`caaadr` `caadar` `caaddr` `cadaar` `cadadr` `caddar` `cadddr` `cdaaar` `cdaadr`
`cdadar` `cdaddr` `cddaar` `cddadr` `cdddar` `cddddr`

### (scheme eval)

Has: `environment` `eval`

### (scheme file)

Hasn't: `call-with-input-file` `call-with-output-file` `delete-file`
`file-exists?` `open-binary-input-file` `open-binary-output-file`
`open-input-file` `open-output-file` `with-input-from-file`
`with-output-to-file`

### (scheme inexact)

Has: `acos` `asin` `atan` `cos` `exp` `finite?` `infinite?` `log` `nan?` `sin`
`sqrt` `tan`

### (scheme lazy)

Has: `delay` `delay-force` `force` `make-promise` `promise?`

### (scheme load)

Hasn't: `load`

### (scheme process-context)

Hasn't: `command-line` `emergency-exit` `exit` `get-environment-variable`
`get-environment-variables`

### (scheme read)

Has: `read`

### (scheme repl)

Has: `interaction-environment`

### (scheme time)

Hasn't: `current-jiffy` `current-second` `jiffies-per-second`

### (scheme write)

Has: `display` `write` `write-shared` `write-simple`
