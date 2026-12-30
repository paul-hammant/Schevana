; What R7RS-small's own text says that a form gives, section by section, and
; more in the same way where it only tells of something: a form, ==> and its value.
; 2.1 and 2.4: identifiers, and labels
'|foo bar| ==> |foo bar|
(symbol->string '|H\x65;llo|) ==> "Hello"
(eq? '|abc| 'abc) ==> #t
(let ((x '#0=(a b c . #0#))) (list (car x) (list-ref x 4))) ==> (a b)
'#0=(a . #0#) ==> #0=(a . #0#)
'(#1=(x) #1#) ==> ((x) (x))
'#0=#(1 #0#) ==> #0=#(1 #0#)
; 4.1
(let ((x 28)) x) ==> 28
''a ==> 'a
'#(a b c) ==> #(a b c)
#u8(64 65) ==> #u8(64 65)
((if #f + *) 3 4) ==> 12
((lambda x x) 3 4 5 6) ==> (3 4 5 6)
((lambda (x y . z) z) 3 4 5 6) ==> (5 6)
(if (> 3 2) (- 3 2) (+ 3 2)) ==> 1
; 4.2
(cond ((assv 'b '((a 1) (b 2))) => cadr) (else #f)) ==> 2
(case (* 2 3) ((2 3 5 7) 'prime) ((1 4 6 8 9) 'composite)) ==> composite
(case (car '(c d)) ((a e i o u) 'vowel) ((w y) 'semivowel) (else => (lambda (x) x))) ==> c
(case 6 ((6) => (lambda (x) (* x 7))) (else 0)) ==> 42
(and 1 2 'c '(f g)) ==> (f g)
(and) ==> #t
(or (memq 'b '(a b c)) (/ 3 0)) ==> (b c)
(or) ==> #f
(cond-expand (full-numbers 'no) ((and r7rs ratios) 'yes) (else 'other)) ==> yes
(cond-expand ((library (scheme base)) 'has) (else 'not)) ==> has
(cond-expand ((or (library (scheme file)) (not exact-closed)) 'has) (else 'not)) ==> not
(let ((x 2) (y 3)) (let* ((x 7) (z (+ x y))) (* z x))) ==> 70
(letrec* ((p (lambda (x) (+ 1 (q (- x 1))))) (q (lambda (y) (if (zero? y) 0 (+ 1 (p (- y 1)))))) (x (p 5)) (y x)) y) ==> 5
(let-values (((root rem) (exact-integer-sqrt 32))) (* root rem)) ==> 35
(let ((a 'a) (b 'b) (x 'x) (y 'y)) (let*-values (((a b) (values x y)) ((x y) (values a b))) (list a b x y))) ==> (x y x y)
(do ((vec (make-vector 5)) (i 0 (+ i 1))) ((= i 5) vec) (vector-set! vec i i)) ==> #(0 1 2 3 4)
(let loop ((numbers '(3 -2 1 6 -5)) (nonneg '()) (neg '())) (cond ((null? numbers) (list nonneg neg)) ((>= (car numbers) 0) (loop (cdr numbers) (cons (car numbers) nonneg) neg)) ((< (car numbers) 0) (loop (cdr numbers) nonneg (cons (car numbers) neg))))) ==> ((6 1 3) (-5 -2))
(define integers (letrec ((next (lambda (n) (delay (cons n (next (+ n 1))))))) (next 0))) (define (head stream) (car (force stream))) (define (tail stream) (cdr (force stream))) (head (tail (tail integers))) ==> 2
(define (stream-filter p? s) (delay-force (if (null? (force s)) (delay '()) (let ((h (car (force s))) (t (cdr (force s)))) (if (p? h) (delay (cons h (stream-filter p? t))) (stream-filter p? t)))))) (define (from n) (delay (cons n (from (+ n 1))))) (car (force (stream-filter (lambda (n) (= n 3000)) (from 0)))) ==> 3000
(define (loop n) (if (= n 0) (delay 'done) (delay-force (loop (- n 1))))) (force (loop 100000)) ==> done
(define count 0) (define p (delay (begin (set! count (+ count 1)) (if (> count x) count (force p))))) (define x 5) (define a (force p)) (set! x 10) (list a (force p)) ==> (6 6)
(eqv? (delay 1) 1) ==> #f
(let ((p (delay (values 1)))) (promise? (make-promise p))) ==> #t
(define radix (make-parameter 10 (lambda (x) (if (and (exact-integer? x) (<= 2 x 16)) x (error "invalid radix"))))) (define (f n) (number->string n (radix))) (list (f 12) (parameterize ((radix 2)) (f 12))) ==> ("12" "1100")
(define radix (make-parameter 10 (lambda (x) (if (<= 2 x 16) x (error "invalid radix"))))) (guard (e (#t (error-object-message e))) (parameterize ((radix 0)) 1)) ==> "invalid radix"
(let ((name 'a)) `(list ,name ',name)) ==> (list a 'a)
`(a ,(+ 1 2) ,@(map abs '(4 -5 6)) b) ==> (a 3 4 5 6 b)
`(( foo ,(- 10 3)) ,@(cdr '(c)) . ,(car '(cons))) ==> ((foo 7) . cons)
`#(10 5 ,(exact (sqrt 4)) ,@(map (lambda (x) (exact (sqrt x))) '(16 9)) 8) ==> #(10 5 2 4 3 8)
`(a `(b ,(foo ,(+ 1 3) d) e) f) ==> (a `(b ,(foo 4 d) e) f)
(define range (case-lambda ((e) (range 0 e)) ((b e) (do ((r '() (cons e r)) (e (- e 1) (- e 1))) ((< e b) r))))) (list (range 3) (range 3 5)) ==> ((0 1 2) (3 4))
; 4.3
(let ((x 'outer)) (let-syntax ((m (syntax-rules () ((m) x)))) (let ((x 'inner)) (m)))) ==> outer
(letrec-syntax ((my-or (syntax-rules () ((my-or) #f) ((my-or e) e) ((my-or e1 e2 ...) (let ((temp e1)) (if temp temp (my-or e2 ...))))))) (let ((x #f) (y 7) (temp 8) (let odd?) (if even?)) (my-or x (let temp) (if y) y))) ==> 7
(define-syntax be-like-begin (syntax-rules () ((be-like-begin name) (define-syntax name (syntax-rules () ((name expr (... ...)) (begin expr (... ...)))))))) (be-like-begin sequence) (sequence 1 2 3 4) ==> 4
(define-syntax tail (syntax-rules ::: () ((_ a b :::) '(b ::: ...)))) (tail 1 2 3) ==> (2 3 ...)
(let ((=> #f)) (cond (#t => 'ok))) ==> ok
(define-syntax simple-let (syntax-rules () ((_ (head ... ((x . y) val) . tail) body1 body2 ...) (syntax-error "expected an identifier but got" (x . y))) ((_ ((name val) ...) body1 body2 ...) ((lambda (name ...) body1 body2 ...) val ...)))) (simple-let ((a 1) (b 2)) (+ a b)) ==> 3
(guard (e (#t (error-object-message e))) (syntax-error "no" 'good)) ==> "no 'good"
; 5
(import (scheme base) (only (scheme char) char-upcase)) (char-upcase #\a) ==> #\A
(define-values (x y) (exact-integer-sqrt 17)) (list x y) ==> (4 1)
(let () (define-values (x y) (values 1 2)) (+ x y)) ==> 3
(define-record-type <pare> (kons x y) pare? (x kar set-kar!) (y kdr)) (list (pare? (kons 1 2)) (pare? (cons 1 2)) (kar (kons 1 2)) (kdr (kons 1 2)) (let ((k (kons 1 2))) (set-kar! k 3) (kar k))) ==> (#t #f 1 2 3)
(define-record-type nothing #f nothing?) (nothing? 1) ==> #f
; 6.1
(list (eqv? 100000000 100000000) (eqv? 0.0 +nan.0) (eqv? "" "") (eqv? '() '()) (eq? 'a 'a) (eq? car car)) ==> (#t #f #f #t #t #t)
(equal? '#1=(a b . #1#) '#2=(a b a b . #2#)) ==> #t
(list (equal? "abc" "abc") (equal? (make-vector 5 'a) (make-vector 5 'a)) (equal? #u8(1 2) (bytevector 1 2)) (equal? #u8(1 2) #u8(1 3))) ==> (#t #t #t #f)
; 6.2
(list (integer? 3.0) (integer? 8/4) (rational? 6/10) (rational? -inf.0) (real? 1e10) (complex? 3)) ==> (#t #t #t #f #t #t)
(list (exact-integer? 32) (exact-integer? 32.0) (exact-integer? 32/5)) ==> (#t #f #f)
(list (max 3 4) (max 3.9 4) (abs -7) (- 3 4 5) (/ 3 4 5) (/ 3)) ==> (4 4.0 7 -6 3/20 1/3)
(call-with-values (lambda () (floor/ 5 2)) list) ==> (2 1)
(call-with-values (lambda () (floor/ -5 2)) list) ==> (-3 1)
(call-with-values (lambda () (floor/ 5 -2)) list) ==> (-3 -1)
(call-with-values (lambda () (truncate/ -5 2)) list) ==> (-2 -1)
(call-with-values (lambda () (truncate/ -5.0 2)) list) ==> (-2.0 -1.0)
(list (gcd 32 -36) (gcd) (lcm 32 -36) (lcm 32.0 -36) (lcm)) ==> (4 0 288 288.0 1)
(list (numerator (/ 6 4)) (denominator (/ 6 4)) (denominator (inexact (/ 6 4)))) ==> (3 2 2.0)
(list (floor -4.3) (ceiling -4.3) (truncate -4.3) (round -4.3) (floor 3.5) (round 3.5) (round 7/2) (round 7)) ==> (-5.0 -4.0 -4.0 -4.0 3.0 4.0 4 7)
(list (rationalize (exact .3) 1/10) (rationalize .3 1/10) (rationalize -3/10 1/10) (rationalize 1/10 1/5)) ==> (1/3 0.3333333333333333 -1/3 0)
(list (square 42) (square 2.0) (sqrt 9)) ==> (1764 4.0 3)
(list (string->number "100") (string->number "100" 16) (string->number "1e2")) ==> (100 256 100.0)
; 6.3 and 6.5
(list (not 3) (not (list 3)) (not #f) (not '()) (boolean? 0) (boolean=? #t #t #t) (boolean=? #f #f #t)) ==> (#f #f #t #f #f #t #f)
(list (symbol? 'nil) (symbol? "bar") (symbol? '()) (symbol=? 'a 'a 'a) (symbol=? 'a 'b)) ==> (#t #f #f #t #f)
(string->symbol "K. Harper, M.D.") ==> |K. Harper, M.D.|
(list (string->symbol "") (string->symbol "12") (string->symbol "a|b") '...  '+ '1+) ==> (|| |12| |a\|b| ... + 1+)
; 6.4
(list (make-list 2 3) (length (make-list 4)) (append '(a (b)) '((c))) (append '(a b) '(c . d)) (append '() 'a)) ==> ((3 3) 4 (a (b) (c)) (a b c . d) a)
(let ((ls (list 'one 'two 'five!))) (list-set! ls 2 'three) ls) ==> (one two three)
(list (member "B" '("a" "b" "c") string-ci=?) (memq 101 '(1)) (memv 101 '(100 101 102)) (assoc 2.0 '((1 1) (2 4) (3 9)) =)) ==> (("b" "c") #f (101 102) (2 4))
(define a '(1 8 2 8)) (define b (list-copy a)) (set-car! b 3) (list a b) ==> ((1 8 2 8) (3 8 2 8))
(let ((x '(((1 . 2) 3 4) (5 6) 7))) (list (caaar x) (cdaar x) (caadr x) (cddar x) (cdadr x) (cadar x) (caaddr '(1 2 (3))) (cddddr '(1 2 3 4 5)))) ==> (1 2 5 (4) (6) 3 3 (5))
; 6.6 and 6.7
(list (char->integer #\x3bb) #\alarm #\delete #\null #\x41 (digit-value #\3) (digit-value #\x0664) (digit-value #\x0AE6) (digit-value #\x0EA6)) ==> (955 #\alarm #\delete #\nul #\A 3 4 0 #f)
(list (char-foldcase #\A) (string-foldcase "ΣΑΣ") (string-upcase "Straw λ") (string-downcase "ABC Δ")) ==> (#\a "σασ" "STRAW Λ" "abc δ")
(define a "12345") (define b (string-copy "abcde")) (string-copy! b 1 a 0 2) b ==> "a12de"
(let ((s (string-copy "abcde"))) (string-copy! s 1 s 0 3) (string-fill! s #\z 4) s) ==> "aabcz"
(list (substring "hello" 1 3) (string-copy "hello" 2) (string->list "apple" 2 4) (string->vector "ABC") (string->vector "ABC" 1) (vector->string #(#\1 #\2 #\3)) (vector->string #(#\a #\b #\c) 1 2)) ==> ("el" "llo" (#\p #\l) #(#\A #\B #\C) #(#\B #\C) "123" "b")
; 6.8 and 6.9
(let ((vec (vector 0 '(2 2 2 2) "Anna"))) (vector-set! vec 1 '("Sue" "Sue")) vec) ==> #(0 ("Sue" "Sue") "Anna")
(list (vector->list #(dah dah didah) 1) (vector->list #(dah dah didah) 1 2) (list->vector '(dididit dah))) ==> ((dah didah) (dah) #(dididit dah))
(define a #(1 8 2 8)) (define b (vector-copy a)) (vector-set! b 0 3) (list b (vector-copy b 1 3)) ==> (#(3 8 2 8) #(8 2))
(define a (vector 1 2 3 4 5)) (define b (vector 10 20 30 40 50)) (vector-copy! b 1 a 0 2) b ==> #(10 1 2 40 50)
(define a (vector 1 2 3 4 5)) (vector-fill! a 'smash 2 4) (list a (vector-append #(a b c) #(d e f))) ==> (#(1 2 smash smash 5) #(a b c d e f))
(let ((bv (bytevector 1 2 3 4))) (bytevector-u8-set! bv 1 3) (list bv (bytevector-u8-ref #u8(1 1 2 3 5 8 13 21) 5) (make-bytevector 2 12) (bytevector) (bytevector-length bv))) ==> (#u8(1 3 3 4) 8 #u8(12 12) #u8() 4)
(define a (bytevector 1 2 3 4 5)) (define b (bytevector 10 20 30 40 50)) (bytevector-copy! b 1 a 0 2) (list b (bytevector-copy a 2 4) (bytevector-append #u8(0 1 2) #u8(3 4 5))) ==> (#u8(10 1 2 40 50) #u8(3 4) #u8(0 1 2 3 4 5))
(list (utf8->string #u8(65)) (string->utf8 "λ") (utf8->string #u8(206 187 65) 2) (string->utf8 "aλb" 1 2)) ==> ("A" #u8(206 187) "A" #u8(206 187))
; 6.10
(list (apply + (list 3 4)) (map cadr '((a b) (d e) (g h))) (map + '(1 2 3) '(10 20)) (string-map char-foldcase "AbdEgH") (vector-map cadr #((a b) (d e)))) ==> (7 (b e h) (11 22) "abdegh" #(b e))
(map * '(1 2 3) '#0=(10 . #0#)) ==> (10 20 30)
(string-map (lambda (c k) ((if (eqv? k #\u) char-upcase char-downcase) c)) "studlycaps xxx" "ululululul") ==> "StUdLyCaPs"
(let ((v '())) (string-for-each (lambda (c d) (set! v (cons (list c d) v))) "abcde" "xy") v) ==> ((#\b #\y) (#\a #\x))
(let ((v (make-vector 5))) (for-each (lambda (i) (vector-set! v i (* i i))) '(0 1 2 3 4)) v) ==> #(0 1 4 9 16)
(call-with-current-continuation (lambda (exit) (for-each (lambda (x) (if (negative? x) (exit x))) '(54 0 37 -3 245 19)) #t)) ==> -3
(call-with-values * -) ==> -1
(let ((path '()) (c #f)) (let ((add (lambda (s) (set! path (cons s path))))) (dynamic-wind (lambda () (add 'connect)) (lambda () (add (call-with-current-continuation (lambda (c0) (set! c c0) 'talk1)))) (lambda () (add 'disconnect))) (if (< (length path) 4) (c 'talk2) (reverse path)))) ==> (connect talk1 disconnect connect talk2 disconnect)
; 6.11
(call-with-current-continuation (lambda (k) (with-exception-handler (lambda (e) (k (list 'condition e))) (lambda () (+ 1 (raise 'an-error)))))) ==> (condition an-error)
(with-exception-handler (lambda (con) (if (string? con) 1 2) 42) (lambda () (+ (raise-continuable "should be a number") 23))) ==> 65
(guard (e ((error-object? e) (list (error-object-message e) (error-object-irritants e)))) (error "BOOM!" 1 "two" '(3))) ==> ("BOOM!" (1 "two" (3)))
(guard (e ((assq 'a e) => cdr) ((assq 'b e))) (raise (list (cons 'b 23)))) ==> (b . 23)
(guard (e (#t (list (read-error? e) (file-error? e) (error-object? e)))) (read (open-input-string "(a"))) ==> (#t #f #t)
; 6.12
(list (eval '(* 7 3) (environment '(scheme base))) (let ((f (eval '(lambda (f x) (f x x)) (environment '(scheme base))))) (f + 10))) ==> (21 20)
(guard (e (#t 'unbound)) (define here 1) (eval 'here (environment '(scheme base)))) ==> unbound
; 6.13
(parameterize ((current-output-port (open-output-string))) (display "piece") (display " by piece ") (display "by piece.") (newline) (get-output-string (current-output-port))) ==> "piece by piece by piece.\n"
(let ((p (open-input-string "a (b c) \"d\" λ"))) (let* ((a (read p)) (b (read p)) (c (read p)) (d (read-char p)) (e (peek-char p)) (f (read-char p)) (g (read-char p))) (list a b c d e f (eof-object? g)))) ==> (a (b c) "d" #\space #\λ #\λ #t)
(parameterize ((current-input-port (open-input-string "one\ntwo"))) (let* ((a (read-line)) (b (read-string 2)) (c (read-string 5)) (d (read-string 1))) (list a b c (eof-object? d) (char-ready?)))) ==> ("one" "tw" "o" #t #t)
(let ((p (open-input-bytevector #u8(1 2 3 4 5 6)))) (let* ((a (read-u8 p)) (b (peek-u8 p)) (c (read-bytevector 2 p)) (v (make-bytevector 4 0)) (n (read-bytevector! v p 1))) (list a b c v n (eof-object? (read-u8 p)) (u8-ready? p)))) ==> (1 2 #u8(2 3) #u8(0 4 5 6) 3 #t #t)
(let ((p (open-output-bytevector))) (write-u8 1 p) (write-bytevector #u8(2 3 4 5) p 1 3) (get-output-bytevector p)) ==> #u8(1 3 4)
(let ((p (open-output-string))) (write 'a p) (write-char #\b p) (write-string "cdef" p 1 3) (write-string "g" p) (flush-output-port p) (get-output-string p)) ==> "abdeg"
(let ((p (open-input-string "x"))) (let ((a (input-port-open? p))) (close-port p) (list a (input-port-open? p) (input-port? p) (output-port? p) (textual-port? p) (binary-port? p) (port? 1)))) ==> (#t #f #t #f #t #f #f)
(let ((p (open-input-string "x"))) (list (call-with-port p read-char) (guard (e (#t 'closed)) (read-char p)))) ==> (#\x closed)
(let ((x (list 'a 'b))) (set-cdr! (cdr x) x) (let ((p (open-output-string))) (write x p) (display x p) (get-output-string p))) ==> "#0=(a b . #0#)#0=(a b . #0#)"
(let* ((x (list 1)) (p (open-output-string))) (write (list x x) p) (write-shared (list x x) p) (write-simple (list x x) p) (get-output-string p)) ==> "((1) (1))(#0=(1) #0#)((1) (1))"
(let ((p (open-output-string))) (write-shared '#0=(#1=(a . #0#) #1# #(#1#)) p) (get-output-string p)) ==> "#0=(#1=(a . #0#) #1# #(#1#))"
