;;; tools/aether.ss — writes Schevana's libraries as Aether modules.
;;;
;;;   scheme --script tools/aether.ss <port> ...   a port, where it lives
;;;   scheme --script tools/aether.ss --all        every port
;;;   scheme --script tools/aether.ss --check      whether what is written is
;;;                                                what it would write now
;;;
;;; Schevana's tree is where tools/upstream.sh says, or $SCHEVANA.
;;;
;;; It reads the libraries as data, as `read` gives them, and says them
;;; again in Aether: a record is a struct, a list or a vector a slice, a
;;; named let that only goes round a `while`, a map a loop, and a procedure
;;; inside another a function of its own, given what it used of the other.
;;; The types come from how the program uses its values: each variable
;;; starts as nothing known, and takes the join of all that reaches it,
;;; until nothing changes.
;;;
;;; tools/aether/ports.ss says what each port takes: its files, the
;;; procedures to start from with the types they are given, and the names
;;; of its own that another module provides. Whatever those procedures
;;; reach is translated with them; the rest is left where it is.
;;;
;;; A form it can't say stops it, with the procedure's name.

(import (chezscheme))

(define root
  (let ([r (path-parent (path-parent (car (command-line))))])
    (if (string=? r "") "." r)))
(define (at-root path) (string-append root "/" path))
;; Schevana's own files
(define upstream
  (or (getenv "SCHEVANA")
      (let-values ([(in out err pid)
                    (open-process-ports
                     (format "exec '~a'" (at-root "tools/upstream.sh"))
                     'line (native-transcoder))])
        (let ([line (get-line out)])
          (when (eof-object? line)
            (display (get-string-all err) (current-error-port))
            (exit 1))
          line))))
(define (at-upstream path) (string-append upstream "/" path))

(define at-work '())   ; the procedures being gone into, for the message
(define (fail fmt . xs)
  (format (current-error-port) "aether.ss: ~a~@[ (in ~a)~]\n"
          (apply format fmt xs) (and (pair? at-work) (car at-work)))
  (exit 1))

;;; ------------------------------------------------------------- the reader

;; Returns the top-level forms of the library in path, each as (comment
;; . form): the comment lines right above it, and the form.
(define (read-library path)
  (let* ([text (call-with-input-file (at-upstream path) get-string-all)]
         [p (open-input-string text)]
         [lib (let loop ()
                (let ([x (read p)])
                  (cond [(eof-object? x) (fail "no library in ~a" path)]
                        [(and (pair? x) (eq? (car x) 'library)) x]
                        [else (loop)])))])
    (map (lambda (x) (cons (comment-above text x) x)) (cddddr lib))))

;; Returns the text of the ;; comment above the definition x, a list of
;; lines, found by the way a definition of the tree's starts a line.
(define (comment-above text x)
  (define (head)
    (and (pair? x) (pair? (cdr x))
         (let ([n (if (pair? (cadr x)) (caadr x) (cadr x))])
           (and (symbol? n)
                (format "\n  (~a ~a~a" (car x) (if (pair? (cadr x)) "(" "")
                        n)))))
  (let* ([h (head)] [at (and h (string-find text h))])
    (if (not at)
        '()
        (let loop ([end at] [lines '()])
          (let* ([start (let back ([i (- end 1)])
                          (if (or (< i 0) (char=? (string-ref text i)
                                                  #\newline))
                              (+ i 1)
                              (back (- i 1))))]
                 [line (substring text start end)])
            (if (and (> (string-length line) 4)
                     (string=? (substring line 0 5) "  ;; "))
                (loop (- start 1)
                      (cons (substring line 5 (string-length line)) lines))
                lines))))))

(define (string-find text s)
  (let ([n (string-length text)] [k (string-length s)])
    (let loop ([i 0])
      (cond [(> (+ i k) n) #f]
            [(let same ([j 0])
               (or (= j k)
                   (and (char=? (string-ref text (+ i j)) (string-ref s j))
                        (same (+ j 1)))))
             (and (or (= (+ i k) n)
                      (memv (string-ref text (+ i k))
                            '(#\space #\) #\newline)))
                  i)]
            [else (loop (+ i 1))]))))

;;; ------------------------------------------------------------ the program

;; What a port says of itself, from tools/aether/ports.ss.
(define port-info '())
(define (info key) (let ([e (assq key port-info)]) (if e (cdr e) '())))

(define globals (make-eq-hashtable))    ; name -> (kind comment . form)
(define records (make-eq-hashtable))    ; name -> rec
(define accessors (make-eq-hashtable))  ; name -> (op rec field)
(define functions (make-eq-hashtable))  ; name -> fun
(define constants (make-eq-hashtable))  ; name -> var, a module's value
(define order '())                      ; functions and values, as reached

(define-record-type rec
  (fields name out (mutable fields) ref? comment))
(define-record-type fld (fields name (mutable type)))

;; A variable. set? is whether set! changes it, captured? whether a
;; procedure inside its own uses it; one that is both lives in its owner's
;; box, which those procedures are handed.
(define-record-type var
  (fields name owner (mutable type) (mutable out) (mutable set?)
          (mutable captured?) (mutable init)))
(define (boxed? v) (and (var-set? v) (var-captured? v) (var-owner v) #t))

;; A procedure. parent is the one it was written inside, or #f; captures
;; are the variables it uses of its parents'; calls, the procedures.
(define-record-type fun
  (fields name parent (mutable params) (mutable body) (mutable ret)
          (mutable captures) (mutable calls) (mutable locals) (mutable out)
          comment))

(define (new-var name owner)
  (let ([v (make-var name owner 'none #f #f #f #f)])
    (when owner (fun-locals-set! owner (cons v (fun-locals owner))))
    v))

(define (new-fun name parent comment)
  (make-fun name parent '() #f 'none '() '() '() #f comment))

(define (symbol-append . xs)
  (string->symbol (apply string-append
                         (map (lambda (x) (if (symbol? x) (symbol->string x)
                                              x))
                              xs))))

(define (take-definition! comment x)
  (define (keep! name kind) (hashtable-set! globals name
                                            (cons* kind comment x)))
  (when (pair? x)
    (case (car x)
      [(define define-worklet define-part)
       (if (pair? (cadr x))
           (keep! (caadr x) 'procedure)
           (keep! (cadr x) 'value))]
      [(define-shader-constant) (keep! (cadr x) 'value)]
      [(define-paint) (keep! (caadr x) 'paint)]
      [(define-compute-shader) (keep! (caadr x) 'compute)]
      [(define-shader-helpers)
       (for-each (lambda (d) (take-definition! '() d)) (cddr x))]
      [(define-record-type) (take-record! comment x)]
      [else (void)])))

(define (merged-fields name)
  (let ([r (hashtable-ref records name #f)]) (if r (rec-fields r) '())))
(define (list-index x xs)
  (let loop ([xs xs] [i 0])
    (cond [(null? xs) #f] [(eq? (car xs) x) i]
          [else (loop (cdr xs) (+ i 1))])))

(define (take-record! comment x)
  (let* ([name (if (pair? (cadr x)) (caadr x) (cadr x))]
         [fields (cdr (or (assq 'fields (cddr x)) '(fields)))]
         [mutable? (exists (lambda (f) (and (pair? f) (eq? (car f) 'mutable)))
                           fields)]
         [flds (map (lambda (f) (make-fld (if (pair? f) (cadr f) f) 'none))
                    fields)]
         ;; records that go in one list are one struct, which says in
         ;; `kind` which of them it is
         [with (find (lambda (m) (memq name m)) (info 'merge))]
         [flds (if with
                   (map (lambda (f)
                          (or (find (lambda (g) (eq? (fld-name g)
                                                     (fld-name f)))
                                    (merged-fields (car with)))
                              f))
                        flds)
                   flds)]
         [r (cond
              [(not with)
               (make-rec name (record-out name) flds mutable?
                         comment)]
              [(hashtable-ref records (car with) #f)
               => (lambda (r)
                    (rec-fields-set! r
                      (append (rec-fields r)
                              (remp (lambda (f) (memq f (rec-fields r)))
                                    flds)))
                    r)]
              [else
               (make-rec name (record-out name)
                         (cons (make-fld 'kind 'int) flds) #f comment)])]
         [tag (and with (list-index name with))])
    (hashtable-set! records name r)
    (hashtable-set! accessors (symbol-append "make-" name)
                    (if with (list 'tagged r tag flds) (list 'make r)))
    (hashtable-set! accessors (symbol-append name "?") (list 'is r tag))
    (for-each
     (lambda (f)
       (let ([get (symbol-append name "-" (fld-name f))])
         (hashtable-set! accessors get (list 'get r f))
         (hashtable-set! accessors (symbol-append get "-set!")
                         (list 'set r f))))
     flds)))

;;; ------------------------------------------------------------------ names

(define reserved
  '("actor" "main" "func" "let" "var" "if" "else" "for" "while" "switch"
    "case" "default" "break" "continue" "return" "defer" "builder" "match"
    "when" "receive" "send" "spawn" "make" "self" "state" "struct" "union"
    "import" "as" "export" "exports" "module" "message" "reply" "extern"
    "null" "const" "in" "after" "callback" "hide" "seal" "except" "try"
    "catch" "panic" "requires" "ensures" "ptr" "int" "long" "float" "bool"
    "byte" "string" "true" "false" "print" "println" "call" "none" "some"
    "ref" "free" "malloc" "heap" "math" "enum" "type" "or" "quote" "sleep"
    "exit" "alpha" "mix" "ink" "stop" "fixed" "seed" "wait" "random"
    "index" "round" "floor" "abs" "time" "y0" "y1" "j0" "j1" "jn" "yn"
    "gamma" "select" "signal" "double" "short" "char" "unsigned" "register"
    "static" "void" "volatile" "goto" "inline" "log" "exp" "pow" "sin"
    "cos"))

(define (snake s)
  (let* ([s (if (symbol? s) (symbol->string s) s)]
         [question? (and (> (string-length s) 1)
                         (char=? (string-ref s (- (string-length s) 1))
                                 #\?))]
         [out (open-output-string)])
    (let loop ([cs (string->list s)])
      (unless (null? cs)
        (let ([c (car cs)] [last? (null? (cdr cs))])
          (cond
            [(and (char=? c #\-) (pair? (cdr cs)) (char=? (cadr cs) #\>))
             (put-string out "_to_") (loop (cddr cs))]
            [(memv c '(#\! #\?)) (loop (cdr cs))]
            [else
             (put-string out
               (case c
                 [(#\-) (if last? "_minus" "_")]
                 [(#\+) "_plus"]
                 [(#\*) "_times"]
                 [(#\/) "_over"]
                 [(#\') "_next"]
                 [else (string (char-downcase c))]))
             (loop (cdr cs))]))))
    (let ([n (get-output-string out)])
      (cond [question? (string-append "is_" n)]
            [(member n reserved) (string-append n "_")]
            [else n]))))

(define (camel s)
  (let loop ([cs (string->list (if (symbol? s) (symbol->string s) s))]
             [up? #t] [acc '()])
    (cond [(null? cs) (list->string (reverse acc))]
          [(memv (car cs) '(#\- #\_)) (loop (cdr cs) #t acc)]
          [else (loop (cdr cs) #f
                      (cons (if up? (char-upcase (car cs)) (car cs)) acc))])))

;; A module's names are read behind its own name, so the prefix a library
;; gives all of its names is dropped.
(define (short-name name)
  (let ([s (symbol->string name)])
    (let loop ([ps (info 'strip)])
      (cond [(null? ps) s]
            [(let ([k (string-length (car ps))])
               (and (> (string-length s) k)
                    (string=? (substring s 0 k) (car ps))))
             (substring s (string-length (car ps)) (string-length s))]
            [else (loop (cdr ps))]))))

(define (global-out name)
  (cond [(assq name (info 'as)) => cadr]
        [else (snake (short-name name))]))
(define (record-out name)
  (cond [(assq name (info 'as)) => cadr]
        [else (camel (short-name name))]))

;;; -------------------------------------------------- what a port says over
;;; A port may put a form of its own where the library has another, for what
;;; Aether has no words for: (replace (form other) ...) wherever it stands,
;;; and (also definition ...), which come after the library's own.

(define (reworded x)
  (let ([others (info 'replace)])
    (define (go x)
      (cond
        [(assoc x others) => cadr]
        [(pair? x) (cons (go (car x)) (go (cdr x)))]
        [else x]))
    (settled (if (null? others) x (go x)) (info 'never))))

;; What never holds in a port, (never name ...), such as a chip's ×, is left
;; out of it: the names' bindings, and what is done only when they hold.
(define (settled x names)
  (define (never? x) (or (eq? x #f) (and (symbol? x) (memq x names))))
  (define (bound? b)
    (and (pair? b)
         (or (memq (car b) names)
             (and (pair? (car b)) (null? (cdar b)) (memq (caar b) names)))))
  (define (go x)
    (if (and (pair? x) (list? x))
        (case (car x)
          [(quote) x]
          [(define define-part lambda)
           `(,(car x) ,(cadr x) ,@(map go (cddr x)))]
          [(let let* let-values let*-values)
           (if (and (pair? (cdr x)) (list? (cadr x)))
               `(,(car x) ,(map go (remp bound? (cadr x))) ,@(map go (cddr x)))
               (map go x))]
          [(if)
           (let ([c (go (cadr x))])
             (cond [(not (never? c)) `(if ,c ,@(map go (cddr x)))]
                   [(null? (cdddr x)) '(void)]
                   [else (go (cadddr x))]))]
          [(when)
           (let ([c (go (cadr x))])
             (if (never? c) '(void) `(when ,c ,@(map go (cddr x)))))]
          [(and)
           (let ([xs (map go (cdr x))])
             (cond [(exists never? xs) #f]
                   [else (let ([xs (remq #t xs)])
                           (cond [(null? xs) #t] [(null? (cdr xs)) (car xs)]
                                 [else `(and ,@xs)]))]))]
          [(not) (let ([c (go (cadr x))]) (if (never? c) #t `(not ,c)))]
          [(cond)
           `(cond ,@(remp (lambda (c) (never? (car c)))
                          (map (lambda (c) (map go c)) (cdr x))))]
          [else (map go x)])
        (if (never? x) #f x)))
  (if (null? names) x (go x)))

;; Returns the forms (op ...) that x holds, first to last.
(define (forms-in op x)
  (cond [(not (pair? x)) '()]
        [(and (eq? (car x) op) (list? x)) (list x)]
        [else (append (forms-in op (car x)) (forms-in op (cdr x)))]))

;; A color a library gives a default, as a definition: (own-colors name)
;; asks a procedure for each by its key, and #f for any other. The port may
;; say which it wants.
(define (take-colors! name wanted forms)
  (define (plain x)   ; a rule's color, and a color that is another's
    (if (and (pair? x) (memq (car x) '(theme-rule theme)))
        (plain (cadr x))
        x))
  (let ([ds (filter (lambda (d) (or (null? wanted)
                                    (memq (cadr (cadr d)) wanted)))
                    (apply append (map (lambda (x)
                                         (forms-in 'color-default! x))
                                       forms)))])
    (take-definition!
     '(";; The colors that the style adds to a palette's, by their names.")
     `(define (,name key)
        (case key
          ,@(map (lambda (d) `[(,(cadr (cadr d))) (alpha ,(plain (caddr d)) 1)])
                 ds)
          [else #f])))
    (take-definition!
     '() `(define ,(symbol-append name '-names)
            ',(map (lambda (d) (cadr (cadr d))) ds)))))

;;; -------------------------------------------------------------- the parser
;;; What the reader gives becomes a tree of a few forms, its variables
;;; records of their own:
;;;
;;;   (const d) (var v) (set! v e) (if a b c) (seq e ...) (values e ...)
;;;   (let ((v . e) ...) body)     (letv (v ...) e body)
;;;   (loop L body) (recur L e ...)       a named let that only goes round
;;;   (do L ((v init . step) ...) test result body)
;;;   (call fun e ...) (prim name e ...) (and e ...) (or e ...)
;;;   (each how lam e ...) (lam (v ...) body) (leave e)

(define nothing (list 'const (void)))   ; what gives no value

(define-record-type loop (fields name (mutable vars) (mutable bad?)
                                 (mutable label)))

(define (lookup env s) (let ([e (assq s env)]) (and e (cdr e))))

(define (parse-body xs env f tails)
  (parse-sequence xs env f tails))

(define (definition? x)
  (and (pair? x) (memq (car x) '(define define-syntax define-worklet))))

;; Parses a body: its definitions, then its expressions.
(define (parse-sequence xs env f tails)
  (cond
    [(null? xs) nothing]
    [(and (pair? (car xs)) (eq? (caar xs) 'use-shader-helpers))
     (parse-sequence (cdr xs) env f tails)]
    [(and (pair? (car xs)) (eq? (caar xs) 'define-syntax))
     (parse-sequence (cdr xs)
                     (cons (cons (cadar xs) (cons 'macro (caddar xs))) env)
                     f tails)]
    [(and (pair? (car xs)) (eq? (caar xs) 'define))
     (let ([x (car xs)])
       (if (or (pair? (cadr x)) (lambda? (caddr x)))
           ;; procedures defined side by side may call each other
           (let split ([ds '()] [xs xs])
             (if (and (pair? xs) (pair? (car xs)) (eq? (caar xs) 'define)
                      (or (pair? (cadar xs)) (lambda? (caddar xs))))
                 (split (cons (car xs) ds) (cdr xs))
                 (let ([env (local-functions (reverse ds) env f)])
                   (parse-sequence xs env f tails))))
           (let ([v (new-var (cadr x) f)])
             (list 'let
                   (list (cons v (parse (caddr x) env f '())))
                   (parse-sequence (cdr xs) (cons (cons (cadr x) v) env)
                                   f tails)))))]
    [(null? (cdr xs)) (parse (car xs) env f tails)]
    [else
     (let ([first (parse (car xs) env f '())]
           [rest (parse-sequence (cdr xs) env f tails)])
       (if (eq? (car rest) 'seq)
           (cons* 'seq first (cdr rest))
           (list 'seq first rest)))]))

(define (lambda? x) (and (pair? x) (eq? (car x) 'lambda)))

(define (unquasi x)
  (cond [(and (pair? x) (eq? (car x) 'unquote)) (cadr x)]
        ;; a list and, after its last item, those of another
        [(and (pair? x) (list? x)
              (exists (lambda (i) (and (pair? i) (eq? (car i)
                                                      'unquote-splicing)))
                      x))
         (let ([k (- (length x) 1)])
           `(append (list ,@(map unquasi (list-head x k)))
                    ,(cadr (list-ref x k))))]
        [(and (pair? x) (list? x) (not (memq 'unquote x)))
         `(list ,@(map unquasi x))]
        [(pair? x) `(cons ,(unquasi (car x))
                          ,(if (and (pair? (cdr x)) (eq? (cadr x) 'unquote))
                               (caddr x)
                               (unquasi (cdr x))))]
        [else `(quote ,x)]))

;; Returns env with the procedures that the definitions ds make. One that is
;; given a procedure (the port lists it with those to be written out) is
;; written out where it is called: (inline env . d).
(define (local-functions ds env f)
  (let*-values
      ([(givens ds) (partition (lambda (d) (and (pair? (cadr d))
                                                (memq (caadr d)
                                                      (info 'inline-inner))))
                               ds)]
       [(names) (map (lambda (d) (if (pair? (cadr d)) (caadr d) (cadr d)))
                     ds)]
       [(funs) (map (lambda (n) (new-fun n f '())) names)]
       [(env) (append (map cons names funs) env)]
       [(env) (fold-left (lambda (env d)
                           (cons (cons (caadr d) (cons* 'inline env d)) env))
                         env givens)])
    (for-each
     (lambda (d g)
       (if (pair? (cadr d))
           (parse-function! g (cdadr d) (cddr d) env)
           (parse-function! g (cadr (caddr d)) (cddr (caddr d)) env)))
     ds funs)
    env))

;; Where the arguments that a procedure inside another takes as a list
;; begin, for one that does.
(define rests (make-eq-hashtable))
(define (packed g args)
  (let ([n (hashtable-ref rests g #f)])
    (if n
        (append (list-head args n)
                (list (cons* 'prim 'list (list-tail args n))))
        args)))

(define (parse-function! g params body env)
  (let* ([names (let flat ([p params])
                  (cond [(null? p) '()]
                        [(symbol? p) (list p)]
                        [else (cons (car p) (flat (cdr p)))]))]
         [vars (map (lambda (n) (new-var n g)) names)])
    (unless (list? params)
      (hashtable-set! rests g (- (length names) 1)))
    (fun-params-set! g vars)
    (fun-body-set! g (parse-sequence body (append (map cons names vars) env)
                                     g '()))))

;; Notes that f uses v, on the way up to v's owner.
(define (use! v f)
  (unless (eq? (var-owner v) f)
    (when (var-owner v)
      (var-captured?-set! v #t)
      (let up ([g f])
        (unless (or (not g) (eq? g (var-owner v)))
          (unless (memq v (fun-captures g))
            (fun-captures-set! g (append (fun-captures g) (list v))))
          (up (fun-parent g))))))
  v)

(define (call-of g args f)
  (when f (fun-calls-set! f (cons g (fun-calls f))))
  (cons* 'call g args))

(define (parse x env f tails)
  (define (p x) (parse x env f '()))
  (define (pt x) (parse x env f tails))
  (define (ps xs) (map p xs))
  (cond
    [(symbol? x)
     (let ([e (lookup env x)])
       (cond [(var? e) (list 'var (use! e f))]
             [(eq? x 'pi) '(prim pi)]
             [(extern-of x) => (lambda (e) (list 'extern e))]
             [(constant-of x) => (lambda (v) (list 'var v))]
             [else (fail "no variable ~s" x)]))]
    [(not (pair? x)) (list 'const x)]
    [(not (symbol? (car x)))
     (if (lambda? (car x))
         (pt `(let ,(map list (cadar x) (cdr x)) ,@(cddar x)))
         (fail "a call of ~s" (car x)))]
    [else
     (let ([e (lookup env (car x))])
       (cond
         [(fun? e) (call-of e (packed e (ps (cdr x))) f)]
         [(loop? e)
          (unless (memq e tails) (loop-bad?-set! e #t))
          (cons* 'recur e (ps (cdr x)))]
         [(and (pair? e) (eq? (car e) 'macro))
          (pt (expand-rules (cdr e) x))]
         [(and (pair? e) (eq? (car e) 'leave)) (list 'leave (p (cadr x)))]
         [(and (pair? e) (eq? (car e) 'inline))
          ;; its arguments mean what they do here, its body what it did there
          (let*-values
              ([(d) (cddr e)]
               [(ps vs) (partition (lambda (b) (lambda? (cdr b)))
                                   (map cons (cdadr d) (cdr x)))]
               [(vars) (map (lambda (b) (new-var (car b) f)) vs)]
               [(inits) (map (lambda (b) (p (cdr b))) vs)]
               [(given) (local-functions
                         (map (lambda (b) `(define ,(car b) ,(cdr b))) ps)
                         env f)]
               [(body) (parse-sequence
                        (cddr d)
                        (append (map (lambda (b) (assq (car b) given)) ps)
                                (map cons (map car vs) vars) (cadr e))
                        f '())])
            (if (null? vars) body (list 'let (map cons vars inits) body)))]
         [e (fail "a call of the variable ~s" (car x))]
         [else (parse-form x env f tails p pt ps)]))]))

(define (parse-form x env f tails p pt ps)
  (define op (car x))
  (case op
    [(quote) (list 'const (cadr x))]
    [(quasiquote) (pt (unquasi (cadr x)))]
    [(car) (if (and (pair? (cadr x)) (eq? (car (cadr x)) 'cddddr))
               (p `(list-ref ,(cadr (cadr x)) 4))
               (cons* 'prim 'car (ps (cdr x))))]
    [(caar cdar cadar caddar cddddr)
     (p (case op
          [(caar) `(car (car ,(cadr x)))]
          [(cdar) `(cdr (car ,(cadr x)))]
          [(cadar) `(cadr (car ,(cadr x)))]
          [(caddar) `(caddr (car ,(cadr x)))]
          [else `(cddr (cddr ,(cadr x)))]))]
    [(if) (list 'if (p (cadr x)) (pt (caddr x))
                (if (null? (cdddr x)) nothing (pt (cadddr x))))]
    [(when unless)
     (list 'if (if (eq? op 'when) (p (cadr x)) (list 'not (p (cadr x))))
           (parse-sequence (cddr x) env f tails) nothing)]
    [(begin) (parse-sequence (cdr x) env f tails)]
    [(not) (list 'not (p (cadr x)))]
    [(and) (if (null? (cdr x)) '(const #t)
               (cons 'and (parse-lasts (cdr x) p pt)))]
    [(or) (cons 'or (parse-lasts (cdr x) p pt))]
    [(set!)
     (let ([v (lookup env (cadr x))])
       (unless (var? v) (fail "set! of ~s" (cadr x)))
       (use! v f)
       (var-set?-set! v #t)
       (list 'set! v (p (caddr x))))]
    [(let)
     (if (symbol? (cadr x))
         (parse-named x env f tails)
         (parse-let (cadr x) (cddr x) env f tails #f))]
    [(let*) (parse-let (cadr x) (cddr x) env f tails #t)]
    [(letrec letrec*)
     (pt `(let () ,@(map (lambda (b) `(define ,@b)) (cadr x)) ,@(cddr x)))]
    [(let-syntax)
     (parse-sequence (cddr x)
                     (append (map (lambda (b)
                                    (cons (car b) (cons 'macro (cadr b))))
                                  (cadr x))
                             env)
                     f tails)]
    [(let-values let*-values)
     (let bind ([bs (cadr x)] [env env])
       (if (null? bs)
           (parse-sequence (cddr x) env f tails)
           (let* ([names (caar bs)]
                  [e (parse (cadar bs) env f '())]
                  [vars (map (lambda (n) (new-var n f)) names)]
                  [body (bind (cdr bs) (append (map cons names vars) env))])
             (if (null? (cdr vars))
                 (list 'let (list (cons (car vars) e)) body)
                 (list 'letv vars e body)))))]
    [(values) (cons 'values (ps (cdr x)))]
    [(cond) (parse-cond (cdr x) env f tails)]
    [(case) (parse-case x env f tails)]
    [(do) (parse-do (cadr x) (caddr x) (cdddr x) env f)]
    [(do-bounded)   ; at most so many rounds, whatever its test says
     (let ([test (cadddr x)])
       (parse-do `((rounds 0 (fx+ rounds 1)) ,@(caddr x))
                 `((or (fx>= rounds ,(cadr x)) ,(car test)) ,@(cdr test))
                 (cddddr x) env f))]
    [(remp)   ; what remains is what the test is false of
     (let ([fn (cadr x)])
       (pt `(filter (lambda ,(cadr fn) (not (begin ,@(cddr fn))))
                    ,(caddr x))))]
    [(for-each vector-for-each map vector-map filter find exists for-all
      fold-left)
     (parse-each x env f)]
    [(call/1cc call/cc)
     (let ([k (caadr (cadr x))])
       (parse-sequence (cddr (cadr x)) (cons (cons k '(leave)) env) f tails))]
    [(apply)
     (if (and (lambda? (cadr x)) (null? (cdddr x)))
         ;; a row's items by name; of (cdr row), all but its first
         (let*-values ([(row first) (if (and (pair? (caddr x))
                                             (eq? (car (caddr x)) 'cdr))
                                        (values (cadr (caddr x)) 1)
                                        (values (caddr x) 0))]
                       [(names) (cadr (cadr x))])
           (pt `(let ([row ,row])
                  (let ,(map (lambda (n i) `[,n (list-ref row ,(+ i first))])
                             names (iota (length names)))
                    ,@(cddr (cadr x))))))
     (cons* 'prim (symbol-append "apply-" (cadr x)) (ps (cddr x))))]
    [(format)
     (cons* 'prim 'format (list 'const (cadr x)) (ps (cddr x)))]
    [(errorf) (list 'prim 'errorf (list 'const (caddr x)))]
    [(with-translation with-scale with-clip with-turn)
     (list 'with op (ps (cadr x)) (parse-sequence (cddr x) env f '()))]
    [(ui-icon-grid)   ; a drawing on a grid of 24, s wide at (x, y)
     (pt `(with-translation (,(caadr x) ,(cadadr x))
            (with-scale ((/ ,(caddr (cadr x)) 24)) ,@(cddr x))))]
    [(random) (list 'prim 'random (p (cadr x)))]
    [else
     (cond
       [(assq op (info 'inline))
        ;; written out where it is called: a procedure given another
        (let* ([d (cddr (hashtable-ref globals op #f))]
               [pairs (map cons (cdadr d) (cdr x))])
          (define (same? b)
            (and (symbol? (cdr b)) (var? (lookup env (cdr b)))))
          (parse `(let ,(map (lambda (b) (list (car b) (cdr b)))
                             (remp same? pairs))
                    ,@(cddr d))
                 (append (map (lambda (b)
                                (cons (car b)
                                      (use! (lookup env (cdr b)) f)))
                              (filter same? pairs))
                         env)
                 f tails))]
       [(hashtable-ref accessors op #f)
        => (lambda (a) (cons* 'field a (ps (cdr x))))]
       [(extern-of op) => (lambda (e) (cons* 'extern e (ps (cdr x))))]
       [(function-of op)
        => (lambda (g)
             (if (rest-of op)
                 (let ([n (rest-of op)] [args (ps (cdr x))])
                   (call-of g (append (list-head args n)
                                      (list (cons* 'prim 'list
                                                   (list-tail args n))))
                            f))
                 (call-of g (ps (cdr x)) f)))]
       [(prim-of op) (cons* 'prim op (ps (cdr x)))]
       [else (fail "no way to say ~s" x)])]))

(define (parse-lasts xs p pt)
  (if (null? (cdr xs))
      (list (pt (car xs)))
      (cons (p (car xs)) (parse-lasts (cdr xs) p pt))))

(define (parse-let bs body env f tails seq?)
  (if (and seq? (pair? bs) (pair? (cdr bs)))
      (parse-let (list (car bs)) `((let* ,(cdr bs) ,@body)) env f tails #f)
      (let-values ([(fs vs) (partition (lambda (b) (lambda? (cadr b))) bs)])
        (let* ([inits (map (lambda (b) (parse (cadr b) env f '())) vs)]
               [vars (map (lambda (b) (new-var (car b) f)) vs)]
               [env2 (if (null? fs)
                         env
                         (local-functions
                          (map (lambda (b) `(define ,@b)) fs) env f))]
               [body (parse-sequence
                      body (append (map cons (map car vs) vars) env2)
                      f tails)])
          (if (null? vars) body (list 'let (map cons vars inits) body))))))

;; A named let: a loop when each call of its name is the last thing the
;; body does, and else a procedure of its own.
(define (parse-named x env f tails)
  (let* ([name (cadr x)] [bs (caddr x)] [body (cdddr x)]
         [inits (map (lambda (b) (parse (cadr b) env f '())) bs)]
         [l (make-loop name '() #f #f)]
         [saved (fun-locals f)]
         [vars (map (lambda (b) (new-var (car b) f)) bs)]
         [b (parse-sequence body
                            (append (list (cons name l))
                                    (map cons (map car bs) vars) env)
                            f (cons l tails))])
    (cond
      [(loop-bad? l)
       (fun-locals-set! f saved)
       (let* ([g (new-fun name f '())] [env (cons (cons name g) env)])
         (parse-function! g (map car bs) body env)
         (call-of g inits f))]
      [else
       (loop-vars-set! l vars)
       (list 'let (map cons vars inits) (list 'loop l b))])))

(define (parse-do bs end body env f)
  (let* ([inits (map (lambda (b) (parse (cadr b) env f '())) bs)]
         [vars (map (lambda (b) (new-var (car b) f)) bs)]
         [env (append (map cons (map car bs) vars) env)]
         [steps (map (lambda (b) (if (null? (cddr b)) #f
                                     (parse (caddr b) env f '())))
                     bs)])
    (list 'do (make-loop 'do vars #f #f)
          (map cons* vars inits steps)
          (parse (car end) env f '())
          (parse-sequence (cdr end) env f '())
          (parse-sequence body env f '()))))

(define (parse-cond cs env f tails)
  (cond
    [(null? cs) nothing]
    [(eq? (caar cs) 'else) (parse-sequence (cdar cs) env f tails)]
    [(null? (cdar cs))
     (list 'or (parse (caar cs) env f '())
           (parse-cond (cdr cs) env f tails))]
    [(eq? (cadar cs) '=>)
     (let ([v (new-var (car (cadr (caddar cs))) f)]
           [e (parse (caar cs) env f '())])
       (list 'let (list (cons v e))
             (list 'if (list 'var v)
                   (parse-sequence (cddr (caddar cs))
                                   (cons (cons (car (cadr (caddar cs))) v)
                                         env)
                                   f tails)
                   (parse-cond (cdr cs) env f tails))))]
    [else
     (list 'if (parse (caar cs) env f '())
           (parse-sequence (cdar cs) env f tails)
           (parse-cond (cdr cs) env f tails))]))

(define (parse-case x env f tails)
  (let* ([subject (parse (cadr x) env f '())]
         [v (and (not (eq? (car subject) 'var)) (new-var 'it f))]
         [it (if v (list 'var v) subject)]
         [body
          (let clauses ([cs (cddr x)])
            (cond
              [(null? cs) nothing]
              [(eq? (caar cs) 'else)
               (parse-sequence (cdar cs) env f tails)]
              [else
               (list 'if
                     (list 'prim 'one-of it (list 'const (caar cs)))
                     (parse-sequence (cdar cs) env f tails)
                     (clauses (cdr cs)))]))])
    (if v (list 'let (list (cons v subject)) body) body)))

(define (parse-each x env f)
  (let* ([lists (map (lambda (l) (parse l env f '())) (cddr x))]
         [n (length lists)] [fn (cadr x)]
         [fn (if (lambda? fn)
                 fn
                 (let ([vs (list-head '(a b c) n)])
                   `(lambda ,vs (,fn ,@vs))))]
         [vars (map (lambda (n) (new-var n f)) (cadr fn))]
         [body (parse-sequence (cddr fn)
                               (append (map cons (cadr fn) vars) env) f '())])
    (cons* 'each (car x) (list 'lam vars body) lists)))

;; syntax-rules, without hygiene: enough for the macros a procedure makes
;; for itself.
(define (expand-rules rules x)
  (define (match? p x)
    (cond [(eq? p '_) #t]
          [(symbol? p) #t]
          [(null? p) (null? x)]
          [(pair? p) (and (pair? x) (match? (car p) (car x))
                          (match? (cdr p) (cdr x)))]
          [else (equal? p x)]))
  (define (bind p x)
    (cond [(symbol? p) (list (cons p x))]
          [(pair? p) (append (bind (car p) (car x)) (bind (cdr p) (cdr x)))]
          [else '()]))
  (define (fill t bs)
    (cond [(symbol? t) (let ([b (assq t bs)]) (if b (cdr b) t))]
          [(pair? t) (cons (fill (car t) bs) (fill (cdr t) bs))]
          [else t]))
  (let ([r (find (lambda (r) (match? (car r) x)) (cddr rules))])
    (unless r (fail "no rule for ~s" x))
    (fill (cadr r) (bind (car r) x))))

;;; --------------------------------------------------------- what is reached

(define (comment-of d) (cadr d))
(define (form-of d) (cddr d))

(define (rest-of name)
  (let ([d (hashtable-ref globals name #f)])
    (and d (eq? (car d) 'procedure)
         (let loop ([p (cdadr (form-of d))] [n 0])
           (cond [(null? p) #f]
                 [(symbol? p) n]
                 [else (loop (cdr p) (+ n 1))])))))

(define (function-of name)
  (or (hashtable-ref functions name #f)
      (let ([d (hashtable-ref globals name #f)])
        (and d (or (memq (car d) '(procedure paint compute)) (clause-of name))
             (let ([f (new-fun name #f (comment-of d))])
               (hashtable-set! functions name f)
               (set! at-work (cons name at-work))
               (let ([x (form-of d)])
                 (cond
                   [(clause-of name)
                    => (lambda (n)
                         (let ([c (list-ref (cdr (caddr x)) n)])
                           (parse-function! f (car c) (cdr c) '())))]
                   [(memq (car d) '(paint compute))
                    (let ([typed (caddr x)])
                      (parse-function! f (append (cdadr x) (map car typed))
                                       (cdddr x) '())
                      (for-each (lambda (v t) (var-type-set! v t))
                                (fun-params f)
                                (append '(int int)
                                        (map (lambda (p)
                                               (if (slot? p)
                                                   'int
                                               (cdr (assq (cadr p)
                                                 '((fixnum . int)
                                                   (flonum . float)
                                                   (color . int)
                                                   (fl-buffer
                                                    . (slice float))
                                                   (fx-buffer
                                                    . (slice int)))))))
                                             typed)))
                      (for-each
                       (lambda (v p)
                         (when (slot? p)
                           (set! slot-vars (cons v slot-vars))
                           (set! slot-funs (cons f slot-funs))))
                       (list-tail (fun-params f) 2) typed))]
                   [else (parse-function! f (cdadr x) (cddr x) '())]))
               (set! at-work (cdr at-work))
               (set! order (cons f order))
               f)))))

;; A port by slots has a compute shader as a function of one number that it
;; writes: the buffer it writes to is the number of the element asked for,
;; and what it would put there is what it returns. So a pixel shader can
;; run it, a pixel an element, where there are no compute shaders.
(define slot-vars '())
(define slot-funs '())
(define (slot? p)
  (and (assq 'slots port-info) (pair? (cddr p)) (eq? (caddr p) 'write)))
(define (slot-var? e) (and (eq? (car e) 'var) (memq (cadr e) slot-vars)))

(define (clause-of name)
  (let ([c (assq name (info 'clause))]) (and c (cadr c))))

(define (constant-of name)
  (or (hashtable-ref constants name #f)
      (let ([d (hashtable-ref globals name #f)])
        (and d (eq? (car d) 'value)
             (let ([v (new-var name #f)])
               (hashtable-set! constants name v)
               (var-out-set! v (global-out name))
               (var-init-set! v (parse (caddr (form-of d)) '() #f '()))
               (set! order (cons v order))
               v)))))

;; Gives each procedure what those it calls need of the procedures around
;; it, until none needs more.
(define (close-captures! fs)
  (let again ()
    (let ([more? #f])
      (for-each
       (lambda (f)
         (for-each
          (lambda (g)
            (for-each
             (lambda (v)
               (unless (or (eq? (var-owner v) f) (memq v (fun-captures f)))
                 (fun-captures-set! f (append (fun-captures f) (list v)))
                 (set! more? #t)))
             (fun-captures g)))
          (fun-calls f)))
       fs)
      (when more? (again)))))

;; Every procedure, those inside others too, each after what it holds.
(define (all-functions)
  (let ([seen '()])
    (define (visit f)
      (unless (memq f seen)
        (set! seen (cons f seen))
        (for-each visit (reverse (fun-calls f)))))
    (for-each (lambda (x) (when (fun? x) (visit x))) (reverse order))
    (reverse seen)))

;;; ------------------------------------------------------------------ types
;;; none (nothing known) · nil (#f where something may be) · int long float
;;; bool char string text (a string that is changed: its bytes) symbol void
;;; ink font · win (a window) · region (a part of its frame) · mark (one of a
;;; glyph's flags) · (row t ...), a list whose items are of types of their
;;; own · (slice t) (tuple t ...) (pair a b) (rec r) (opt t) (box t)

(define (numeric? t) (memq t '(int long float)))
(define changed? #f)

(define (join a b)
  (define (is x y) (or (and (eq? a x) (eq? b y)) (and (eq? a y) (eq? b x))))
  (cond
    [(equal? a b) a]
    [(eq? a 'none) b]
    [(eq? b 'none) a]
    [(is 'nil 'bool) 'bool]
    [(is 'nil 'void) 'void]
    [(eq? a 'nil) (if (and (pair? b) (eq? (car b) 'opt)) b (list 'opt b))]
    [(eq? b 'nil) (join b a)]
    [(and (pair? a) (eq? (car a) 'opt))
     (list 'opt (join (cadr a) (if (and (pair? b) (eq? (car b) 'opt))
                                   (cadr b)
                                   b)))]
    [(and (pair? b) (eq? (car b) 'opt)) (join b a)]
    [(and (numeric? a) (numeric? b))
     (cond [(or (eq? a 'float) (eq? b 'float)) 'float]
           [else 'long])]
    [(is 'int 'ink) 'ink]
    [(is 'symbol 'ink) 'ink]
    [(is 'int 'symbol) 'ink]
    [(is 'symbol 'font) 'font]
    [(is 'char 'symbol) 'symbol]
    [(is 'text 'string) 'text]
    [(is 'symbol 'string) 'string]
    [(eq? a 'void) b]
    [(eq? b 'void) a]
    ;; a row whose numbers weren't known at first
    [(and (row? a) (pair? b) (eq? (car b) 'slice)) a]
    [(and (row? b) (pair? a) (eq? (car a) 'slice)) b]
    [(or (eq? a 'pt) (eq? b 'pt))
     (let ([p (if (eq? a 'pt) b a)])
       (if (and (pair? p) (eq? (car p) 'pair)
                (for-all (lambda (t) (memq t '(none int long float)))
                         (cdr p)))
           'pt
           (fail "~s and ~s are not one type" a b)))]
    [(and (pair? a) (pair? b) (eq? (car a) (car b))
          (= (length a) (length b)))
     (cons (car a) (map join (cdr a) (cdr b)))]
    [else (fail "~s and ~s are not one type" a b)]))

(define (grow! old new set)
  (let ([t (join old new)])
    (unless (equal? t old) (set! changed? #t) (set t))))
(define (grow-var! v t) (grow! (var-type v) t (lambda (t) (var-type-set! v t))))
(define (grow-field! f t)
  (grow! (fld-type f) t (lambda (t) (fld-type-set! f t))))

(define (strip-opt t) (if (and (pair? t) (eq? (car t) 'opt)) (cadr t) t))
(define (element t)
  (let ([t (strip-opt t)])
    (cond [(eq? t 'none) 'none]
          [(and (pair? t) (memq (car t) '(slice box))) (cadr t)]
          [(memq t '(string text)) 'char]
          [else (fail "~s has no elements" t)])))

;; The type of a quoted value.
(define (datum-type d)
  (cond
    [(eq? d (void)) 'void]
    [(eq? d #f) 'nil]
    [(boolean? d) 'bool]
    [(char? d) 'char]
    [(string? d) 'string]
    [(symbol? d) 'symbol]
    [(flonum? d) 'float]
    [(and (integer? d) (exact? d)) (if (<= -2147483648 d 2147483647)
                                       'int
                                       (if (<= d #xffffffff) 'long 'long))]
    [(rational? d) 'float]
    [(null? d) '(slice none)]
    [(bytevector? d) '(slice byte)]
    [(vector? d) (list 'slice (fold-left join 'none
                                         (map datum-type (vector->list d))))]
    [(plist? d) 'plist]
    [(list? d) (list 'slice (fold-left join 'none (map datum-type d)))]
    [(pair? d) (list 'pair (datum-type (car d)) (datum-type (cdr d)))]
    [else (fail "the value ~s" d)]))

(define (plist? d)
  (and (list? d) (pair? d) (pair? (cdr d)) (even? (length d))
       (let loop ([d d])
         (or (null? d)
             (and (symbol? (car d))
                  (or (number? (cadr d)) (boolean? (cadr d)))
                  (loop (cddr d)))))))

;; Whether e is arithmetic kept within a number too large for an int to
;; hold on the way: a generator's step.
(define (wide-modulus? e)
  (and (eq? (car e) 'const) (number? (cadr e)) (>= (cadr e) 2147483647)))

;; Whether the variable v is asked anywhere whether it is #f. An argument
;; no one asks that of is always there, whatever gave it.
(define tests (make-eq-hashtable))
(define (tested? v) (hashtable-ref tests v #f))
(define (find-tests! e)
  (define (test! e)
    (case (car e)
      [(var) (hashtable-set! tests (cadr e) #t)]
      [(field) (when (eq? (caadr e) 'get)
                 (hashtable-set! tests (caddr (cadr e)) #t))]))
  (when (and (pair? e) (list? e))
    (case (car e)
      [(const) (void)]
      [(if not) (test! (cadr e)) (for-each find-tests! (cdr e))]
      [(and or) (for-each test! (cdr e)) (for-each find-tests! (cdr e))]
      [(let do)
       (for-each (lambda (b)
                   (if (eq? (car e) 'let)
                       (find-tests! (cdr b))
                       (begin (find-tests! (cadr b))
                              (when (cddr b) (find-tests! (cddr b))))))
                 (if (eq? (car e) 'let) (cadr e) (caddr e)))
       (for-each find-tests! (cddr e))]
      [else (for-each find-tests! (cdr e))])))

;; A setting's type, by its key: (key type) as the extern lists them, or a
;; float.
(define (keyed-type x args)
  (let ([k (let one ([k (car (last-pair args))])
             (if (eq? (car k) 'if) (one (caddr k)) k))])   ; one of two keys
    (cond [(and (eq? (car k) 'const) (assq (cadr k) (cadddr x))) => cadr]
          [else 'float])))

(define (infer e)
  (case (car e)
    [(const) (datum-type (cadr e))]
    [(var) (var-type (cadr e))]
    [(set!) (grow-var! (cadr e) (infer (caddr e))) 'void]
    [(if)
     (infer (cadr e))
     (let ([a (infer (caddr e))] [b (infer (cadddr e))])
       ;; what is done only when something holds gives nothing, whatever it is
       ;; (where a text's drawing ends is a number no one asked for)
       (if (or (and (eq? b 'void) (eq? a 'float))
               (and (eq? a 'void) (eq? b 'float)))
           'void
           (join a b)))]
    [(not) (infer (cadr e)) 'bool]
    [(seq) (let loop ([es (cdr e)])
             (if (null? (cdr es))
                 (infer (car es))
                 (begin (infer (car es)) (loop (cdr es)))))]
    [(values) (cons 'tuple (map infer (cdr e)))]
    [(let)
     (for-each (lambda (b) (grow-var! (car b) (infer (cdr b)))) (cadr e))
     (infer (caddr e))]
    [(letv)
     (let ([t (infer (caddr e))])
       (unless (eq? t 'none)
         (for-each grow-var! (cadr e) (cdr t))))
     (infer (cadddr e))]
    [(loop) (infer (caddr e))]
    [(recur)
     (for-each grow-var! (loop-vars (cadr e)) (map infer (cddr e)))
     'none]
    [(leave) (list 'left (infer (cadr e))) 'none]
    [(do)
     (for-each (lambda (b)
                 (grow-var! (car b) (infer (cadr b)))
                 (when (cddr b) (grow-var! (car b) (infer (cddr b)))))
               (caddr e))
     (infer (cadddr e))
     (infer (list-ref e 5))
     (infer (list-ref e 4))]
    [(and)
     (let ([ts (map infer (cdr e))])
       (let ([t (car (last-pair ts))])
         (if (null? (cdr ts)) t (join 'nil t))))]
    [(or)
     (let ([ts (map infer (cdr e))])
       (fold-left join (car (last-pair ts))
                  (map strip-opt (list-head ts (- (length ts) 1)))))]
    [(call)
     (let ([f (cadr e)])
       (unless (= (length (cddr e)) (length (fun-params f)))
         (fail "~s takes ~a arguments" (fun-name f)
               (length (fun-params f))))
       (for-each (lambda (v t) (grow-var! v (if (tested? v) t (strip-opt t))))
                 (fun-params f) (map infer (cddr e)))
       (for-each (lambda (v a) (demand! a (var-type v)))
                 (fun-params f) (cddr e))
       (fun-ret f))]
    [(field) (infer-field (cadr e) (map infer (cddr e)))]
    [(extern)
     (let ([x (cadr e)])
       (for-each infer (cddr e))
       (if (eq? (caddr x) 'keyed) (keyed-type x (cddr e)) (cadddr x)))]
    [(with) (for-each infer (caddr e)) (infer (cadddr e)) 'void]
    [(each) (infer-each e)]
    [(prim) (infer-prim (cadr e) (cddr e))]
    [else (fail "infer ~s" (car e))]))

;; A list is of one type wherever it goes: where e's value goes to a place
;; of type t, what e comes from is of that type too.
(define (demand! e t)
  (define (list-type? t)
    (let ([t (strip-opt t)]) (and (pair? t) (memq (car t) '(slice row)))))
  (when (list-type? t)
    (case (car e)
      [(var)
       (when (list-type? (var-type (cadr e)))
         (grow-var! (cadr e) (if (eq? (car (var-type (cadr e))) 'opt)
                                 t
                                 (strip-opt t))))]
      [(if) (demand! (caddr e) t) (demand! (cadddr e) t)]
      [(seq let letv) (demand! (car (last-pair e)) t)]
      [(loop) (demand! (caddr e) t)]
      [(do) (demand! (list-ref e 4) t)]
      [(call)
       (when (list-type? (fun-ret (cadr e)))
         (grow! (fun-ret (cadr e)) (strip-opt t)
                (lambda (t) (fun-ret-set! (cadr e) t))))]
      [(prim)
       (case (cadr e)
         [(cons) (demand! (cadddr e) t)]
         [(append) (for-each (lambda (e) (demand! e t)) (cddr e))]
         [(list)
          (when (eq? (car (strip-opt t)) 'slice)
            (for-each (lambda (e) (demand! e (cadr (strip-opt t))))
                      (cddr e)))]
         [else (void)])]
      [else (void)])))

(define (rec-type r) (list 'rec r))

(define (infer-field a ts)
  (let ([r (cadr a)])
    (case (car a)
      [(make) (for-each keep! (rec-fields r) ts) (rec-type r)]
      [(tagged) (for-each keep! (cadddr a) ts) (rec-type r)]
      [(is) 'bool]
      [(get) (fld-type (caddr a))]
      [(set) (keep! (caddr a) (cadr ts)) 'void])))
(define (keep! f t) (grow-field! f (if (tested? f) t (strip-opt t))))

(define (infer-each e)
  (let* ([how (cadr e)] [lam (caddr e)] [vars (cadr lam)]
         [ts (map infer (cdddr e))])
    (cond
      [(eq? how 'fold-left)
       (grow-var! (car vars) (car ts))
       (for-each (lambda (v t) (grow-var! v (element t))) (cdr vars) (cdr ts))
       (grow-var! (car vars) (infer (caddr lam)))
       (var-type (car vars))]
      [else
       (for-each (lambda (v t) (grow-var! v (element t))) vars ts)
       (let ([t (infer (caddr lam))])
         (case how
           [(map vector-map) (list 'slice t)]
           [(filter) (car ts)]
           [(find) (join 'nil (element (car ts)))]
           [(exists for-all) 'bool]
           [else 'void]))])))

;;; ------------------------------------------------------------- primitives
;;; Each has a rule for its type, from its arguments and their types, and a
;;; way to be written, from its arguments: a string, or a pair of a string
;;; and how tightly it binds.

(define prims (make-eq-hashtable))   ; name -> (typer . writer)
(define (prim-of name) (hashtable-ref prims name #f))
(define-syntax define-prim
  (syntax-rules ()
    [(_ (name ...) typer writer)
     (let ([t typer] [w writer])
       (for-each (lambda (n) (hashtable-set! prims n (cons t w)))
                 '(name ...)))]))

(define (infer-prim name args)
  (let ([ts (map infer args)] [p (prim-of name)])
    (unless p (fail "no primitive ~s" name))
    (if (procedure? (car p)) ((car p) args ts) (car p))))

(define (joined args ts) (fold-left join 'none ts))
(define (joined-number args ts)
  (let ([t (fold-left join 'none
                      (map (lambda (t) (if (eq? t 'nil) 'none (strip-opt t)))
                           ts))])
    (if (memq t '(none int long float)) t
        (fail "arithmetic on ~s" ts))))

;; Writes a chain of an operator, its operands one numeric type or mixed.
(define (chain op level)
  (lambda (args)
    (cons (join-strings
           (let loop ([as args] [first? #t])
             (if (null? as) '()
                 (cons (let ([n (if first? level (+ level 1))] [a (car as)])
                         (if (eq? (strip-opt (type a)) (type a))
                             (tight a n)
                             (say-tight-as a (strip-opt (type a)) n)))
                       (loop (cdr as) #f))))
           (string-append " " op " "))
          level)))

(define (join-strings xs sep)
  (if (null? xs) ""
      (fold-left (lambda (a b) (string-append a sep b)) (car xs) (cdr xs))))

(define (writer-of name) (lambda (args) (call-text name args)))
(define (call-text name args)
  (cons (format "~a(~a)" name (join-strings (map say args) ", ")) 99))

(define (tight e level)
  (let ([x (say* e)])
    (if (< (cdr x) level) (format "(~a)" (car x)) (car x))))

(define (type e) (infer e))
;; A port that is quotable is written in words that a quote can hold, which
;; ae3d.shaderlib has and OpenGL's language too; it has no casts.
(define (quotable?) (and (assq 'quotable port-info) #t))
(define shader-words
  '(("fmin" . "min") ("fmax" . "max") ("imin" . "min_int")
    ("imax" . "max_int") ("fabs_of" . "abs") ("iabs_of" . "abs_int")
    ("math.sin" . "sin") ("math.cos" . "cos") ("math.sqrt" . "sqrt")
    ("math.atan2" . "atan2") ("math.pow" . "pow") ("math.floor" . "floor")
    ("math.ceil" . "ceil")))
(define (word name)
  (let ([w (and (quotable?) (assoc name shader-words))])
    (if w (cdr w) name)))

(define (typed name)   ; imax or fmax, by what is compared
  (lambda (args)
    (let* ([t (fold-left join 'none (map (lambda (a) (strip-opt (type a)))
                                         args))]
           [p (case t [(float) "f"] [(long) "l"] [else "i"])])
      (let nest ([as (map (lambda (a) (say-as a t)) args)])
        (if (null? (cdr as))
            (cons (car as) (if (null? (cdr args)) 0 99))
            (nest (cons (format "~a(~a, ~a)" (word (string-append p name))
                                (car as) (cadr as))
                        (cddr as))))))))

(define-prim (+ fx+ fl+) joined-number (chain "+" 10))
(define-prim (* fx* fl*) joined-number (chain "*" 11))
(define-prim (- fx- fl-) joined-number
  (lambda (args)
    (if (null? (cdr args))
        (cons (string-append "-" (tight (car args) 12)) 11)
        ((chain "-" 10) args))))
(define-prim (/ fl/) 'float
  (lambda (args)
    (if (and (eq? (strip-opt (type (car args))) 'int)
             (not (eq? (strip-opt (type (cadr args))) 'float)))
        (cons (format "~a / ~a" (say-tight-as (car args) 'float 11)
                      (tight (cadr args) 12))
              11)
        ((chain "/" 11) args))))
(define-prim (quotient fxquotient) joined-number
  (lambda (args)
    (if (exists (lambda (a) (eq? (strip-opt (type a)) 'float)) args)
        (format "quotient(~a, ~a)" (say-as (car args) 'float)
                (say-as (cadr args) 'float))
        ((chain "/" 11) args))))
(define-prim (remainder fxremainder) joined-number (chain "%" 11))
(define-prim (mod fxmod modulo flmod)
  (lambda (args ts)
    (let ([t (joined-number args ts)])
      ;; what is kept below 2^31 - 1 fits an int again
      (if (and (wide-modulus? (cadr args)) (not (eq? t 'float))) 'int t)))
  (lambda (args)
    (cond
      [(wide-modulus? (cadr args))
       (cons (format "(~a % ~a) as int" (say-wide (car args))
                     (say (cadr args)))
             12)]
      [else ((typed "mod") args)])))
(define-prim (fxlogand fxand)
  (lambda (args ts)
    (if (wide-modulus? (cadr args)) 'long (joined-number args ts)))
  (lambda (args)
    (if (wide-modulus? (cadr args))
        (cons (format "~a & ~a" (say-wide (car args)) (say (cadr args))) 5)
        ((chain "&" 5) args))))
(define-prim (fxior fxlogor) joined-number (chain "|" 3))
(define-prim (fxxor fxlogxor) joined-number (chain "^" 4))
(define-prim (fxsll) (lambda (args ts) (car ts)) (chain "<<" 9))
;; a word of 32 bits is shifted without its sign, as a fixnum is
(define-prim (fxsrl) (lambda (args ts) (car ts))
  (lambda (args)
    (if (eq? (type (car args)) 'long)
        ((chain ">>" 9) args)
        (call-text "shr" args))))
(define-prim (min fxmin flmin) joined-number (typed "min"))
(define-prim (max fxmax flmax) joined-number (typed "max"))
(define-prim (abs fxabs flabs) joined-number (typed "abs_"))
(hashtable-set! prims 'abs
  (cons joined-number
        (lambda (args)
          (call-text (word (if (eq? (strip-opt (type (car args))) 'float)
                               "fabs_of" "iabs_of"))
                     args))))
(hashtable-set! prims 'fxabs (hashtable-ref prims 'abs #f))
(hashtable-set! prims 'flabs (hashtable-ref prims 'abs #f))

(define (float-call name)
  (lambda (args)
    (cons (format "~a(~a)" (word name)
                  (join-strings (map (lambda (a) (say-as a 'float)) args)
                                ", "))
          99)))
(define-prim (sin flsin) 'float (float-call "math.sin"))
(define-prim (cos flcos) 'float (float-call "math.cos"))
(define-prim (sqrt flsqrt) 'float (float-call "math.sqrt"))
(define-prim (atan) 'float (float-call "math.atan2"))
(define-prim (expt) 'float (float-call "math.pow"))
(define-prim (clamp01) 'float (float-call "clamp01"))
(define-prim (pi) 'float (lambda (args) "PI"))
(define (rounding name)
  (lambda (args)
    (if (eq? (type (car args)) 'float)
        ((float-call name) args)
        (say* (car args)))))
(define-prim (floor flfloor) joined-number (rounding "math.floor"))
(define-prim (ceiling) joined-number (rounding "math.ceil"))
(define-prim (round flround) joined-number (rounding "round_even"))
(define-prim (exact flonum->fixnum) 'int
  (lambda (args) (cons (say-tight-as (car args) 'int 0) 12)))
(define-prim (inexact fixnum->flonum) 'float
  (lambda (args) (cons (say-tight-as (car args) 'float 0) 12)))

(define (compare op)
  (lambda (args)
    (let* ([t (fold-left join 'none (map (lambda (a) (strip-opt (type a)))
                                         args))]
           [one (lambda (a b)
                  (format "~a ~a ~a" (say-tight-as a t 8) op
                          (say-tight-as b t 8)))])
      (if (null? (cddr args))
          (cons (one (car args) (cadr args)) 7)
          (cons (format "~a && ~a" (one (car args) (cadr args))
                        (one (cadr args) (caddr args)))
                2)))))
(define-prim (= fx= fl= char=? string=?) 'bool (compare "=="))
(define-prim (< fx< fl< char<?) 'bool (compare "<"))
(define-prim (> fx> fl>) 'bool (compare ">"))
(define-prim (<= fx<= fl<= char<=?) 'bool (compare "<="))
(define-prim (>= fx>= fl>=) 'bool (compare ">="))
(define-prim (eq? eqv? equal?) 'bool
  (lambda (args)
    (let ([t (fold-left join 'none (map type args))])
      (cond [(equal? t '(slice int)) (call-text "same_ints" args)]
            [(equal? t '(slice (slice int)))
             (call-text "same_int_lists" args)]
            [else ((compare "==") args)]))))
(define-prim (zero? fxzero?) 'bool
  (lambda (args)
    (cons (format "~a == ~a" (tight (car args) 8)
                  (if (eq? (type (car args)) 'float) "0.0" "0"))
          7)))
(define-prim (even?) 'bool
  (lambda (args) (cons (format "~a % 2 == 0" (tight (car args) 11)) 7)))
(define-prim (null?) 'bool
  (lambda (args) (cons (format "~a == 0" (length-text (car args))) 7)))

(define (length-text e)
  (if (eq? (strip-opt (type e)) 'string)
      (format "letters(~a)" (say e))   ; characters, as Scheme counts them
      (format "~a.len" (tight-plain e))))
;; e as an index or a plain operand: there, if it was asked for before.
(define (plain e) (say-as e (strip-opt (type e))))
(define (tight-plain e) (say-tight-as e (strip-opt (type e)) 99))

;; Strings and characters. A character is its code.
(define-prim (char->integer) 'int (lambda (args) (say* (car args))))
(define-prim (string-ref) 'char
  (lambda (args)
    (let ([s (format "~a[~a]" (tight-plain (car args))
                     (plain (cadr args)))])
      (cons s 99))))
(define (makes-text! e)
  (case (car e)
    [(var) (grow-var! (cadr e) 'text)]
    [else (void)]))
(define-prim (string-set!)
  (lambda (args ts) (makes-text! (car args)) 'void)
  (lambda (args)
    (cons (format "~a[~a] = ~a" (tight-plain (car args)) (plain (cadr args))
                  (say (caddr args)))
          0)))
(define-prim (string-length vector-length length fxvector-length
              flvector-length bytevector-length)
  'int (lambda (args) (cons (length-text (car args)) 99)))
(define-prim (make-string) 'text (writer-of "text_of"))
(define-prim (string-copy) 'text (writer-of "text_copy"))
(define-prim (substring) 'string (writer-of "text_between"))
(define-prim (string) 'string (writer-of "letter"))
(define-prim (char-upcase) 'char (writer-of "upper"))
(define-prim (string->list) '(slice char) (writer-of "letters_of"))
(define-prim (string-upcase) 'string (writer-of "string.to_upper"))
(define-prim (string-downcase) 'string (writer-of "string.to_lower"))
(define-prim (string-titlecase) 'string (writer-of "titlecase"))
(define-prim (string->symbol) 'symbol (lambda (args) (say* (car args))))
(define-prim (symbol->string) 'string (lambda (args) (say* (car args))))
(define-prim (number->string) 'string
  (lambda (args) (format "\"${~a}\"" (say (car args)))))
(define-prim (string-append) 'string
  (lambda (args)
    (format "\"~a\"" (apply string-append
                            (map (lambda (a) (format "${~a}" (plain a)))
                                 args)))))

;; Vectors and lists are slices.
(define-prim (vector-ref fxvector-ref flvector-ref fx-ref fl-ref list-ref
              unbox)
  (lambda (args ts)
    (if (row? (strip-opt (car ts)))
        (row-type (strip-opt (car ts)) (cadr (cadr args)))
        (element (car ts))))
  (lambda (args)
    (if (row? (strip-opt (type (car args))))
        (item-text (car args) (cadr (cadr args)))
        (if (quotable?)
            ;; a shader's buffer is of floats: a word is two halves in it
            (cons (format "~a(~a, ~a)"
                          (if (equal? (type (car args)) '(slice float))
                              "floats_at_i" "word_of")
                          (plain (car args)) (plain (cadr args)))
                  99)
            (cons (format "~a[~a]" (tight-plain (car args))
                          (if (null? (cdr args)) "0" (plain (cadr args))))
                  99)))))
(define-prim (bytevector-u8-ref) 'int
  (lambda (args)
    (cons (format "~a[~a] as int" (tight-plain (car args))
                  (plain (cadr args)))
          12)))
(define-prim (vector-set! fxvector-set! flvector-set! fx-set! fl-set!)
  (lambda (args ts)
    (unless (slot-var? (car args))
      (grow-elements! (car args) (caddr ts)))
    'void)
  (lambda (args)
    (cons (if (slot-var? (car args))
              (format "if ~a == ~a { slot_ = ~a }" (plain (cadr args))
                      (tight-plain (car args))
                      (say-as (caddr args) 'float))
              (format "~a[~a] = ~a" (tight-plain (car args))
                      (plain (cadr args))
                      (say-as (caddr args) (element (type (car args))))))
          0)))
(define (grow-elements! e t)
  (when (eq? (car e) 'var)
    (grow-var! (cadr e)
               (if (and (pair? (var-type (cadr e)))
                        (eq? (car (var-type (cadr e))) 'opt))
                   (list 'opt (list 'slice t))
                   (list 'slice t)))))
(define-prim (bytevector-u8-set!) 'void
  (lambda (args)
    (cons (format "~a[~a] = ~a" (tight-plain (car args)) (plain (cadr args))
                  (say (caddr args)))
          0)))
(define-prim (bytevector-u32-native-set!) 'void (writer-of "put_pixel"))
(define-prim (set-box!)
  (lambda (args ts)
    (when (eq? (caar args) 'var)
      (grow-var! (cadar args) (list 'slice (cadr ts))))
    'void)
  (lambda (args)
    (cons (format "~a[0] = ~a" (tight-plain (car args)) (say (cadr args)))
          0)))
(define-prim (box) (lambda (args ts) (list 'slice (car ts))) #f)
;; A list whose items are not of one type is a row: a struct of its own,
;; or, for a word and four numbers, a region of a window's frame.
(define (row? t) (or (eq? t 'region) (and (pair? t) (eq? (car t) 'row))))
(define (mixed? ts)
  (and (exists numeric? ts) (exists (lambda (t) (memq t '(symbol string nil)))
                                    ts)))
(define-prim (list)
  (lambda (args ts)
    (cond [(not (mixed? ts)) (list 'slice (joined args ts))]
          [(memq 'none ts) 'none]
          [(and (= (length ts) 5) (eq? (car ts) 'symbol)) 'region]
          [else (cons 'row (map (lambda (t) (if (numeric? t) 'float t))
                                ts))]))
  #f)
(define (row-field t n)
  (list-ref (if (eq? t 'region) '("kind" "x" "y" "w" "h")
                '("a" "b" "c" "d" "e" "f"))
            n))
(define (row-type t n)
  (if (eq? t 'region) (if (= n 0) 'symbol 'float) (list-ref (cdr t) n)))
(define (row-text t args)
  (format "~a { ~a }" (type-text t)
          (join-strings
           (map (lambda (a n) (format "~a: ~a" (row-field t n)
                                      (say-as a (row-type t n))))
                args (iota (length args)))
           ", ")))
(define-prim (vector flvector) (lambda (args ts)
                                 (list 'slice (joined args ts)))
  #f)
;; The item n of a list, whichever way it is asked for.
(define (define-item! name n)
  (hashtable-set! prims name
    (cons (lambda (args ts)
            (let ([t (strip-opt (car ts))])
              (cond [(memq t '(none nil)) 'none]
                    [(row? t) (row-type t n)]
                    [else (element t)])))
          (lambda (args) (item-text (car args) n)))))
(define (item-text e n)
  (let ([t (strip-opt (type e))])
    (cons (if (row? t)
              (format "~a.~a" (tight-plain e) (row-field t n))
              (format "~a[~a]" (tight-plain e) n))
          99)))
(define-item! 'caddr 2)
(define-item! 'cadddr 3)
(define-prim (pair?) 'bool
  (lambda (args) (cons (format "~a > 0" (length-text (car args))) 7)))
(define-prim (make-vector make-fxvector make-flvector)
  (lambda (args ts) (list 'slice (if (null? (cdr ts)) 'float (cadr ts)))) #f)
(define-prim (make-bytevector) '(slice byte) #f)
(define-prim (flvector-fill!) 'void (writer-of "fill_floats"))
(define-prim (cons)
  (lambda (args ts)
    (let ([t (strip-opt (cadr ts))])
      (cond [(and (pair? t) (eq? (car t) 'slice) (eq? (car ts) 'symbol)
                  (numeric? (cadr t)))
             'region]   ; a word before a box
            [(and (pair? t) (eq? (car t) 'slice))
             (join t (list 'slice (car ts)))]
            [(eq? t 'none) 'none]
            [(point? (car ts) t) 'pt]
            [(and (eq? (caar args) 'const) (memq (cadar args) '(ink width)))
             'mark]
            [else (list 'pair (car ts) t)])))
  #f)
(define-prim (cons*)
  (lambda (args ts)
    (if (null? (cdr ts))
        (car ts)
        (let ([t (infer-prim 'cons* (cdr args))])
          ((car (prim-of 'cons)) args (list (car ts) t)))))
  #f)
(define (pt? t) (eq? t 'pt))
(define-prim (car)
  (lambda (args ts)
    (let ([t (strip-opt (car ts))])
      (cond [(memq t '(none nil)) 'none]
            [(pt? t) 'float]
            [(row? t) (row-type t 0)]
            [(eq? (car t) 'pair) (cadr t)]
            [else (element t)])))
  (lambda (args)
    (let ([t (strip-opt (type (car args)))])
      (cons (format "~a~a" (tight-plain (car args))
                    (cond [(pt? t) ".x"]
                          [(row? t) (string-append "." (row-field t 0))]
                          [(eq? (car t) 'pair) ".head"]
                          [else "[0]"]))
            99))))
(define-prim (cdr)
  (lambda (args ts)
    (let ([t (strip-opt (car ts))])
      (cond [(memq t '(none nil)) 'none]
            [(pt? t) 'float]
            [(eq? t 'region) '(slice float)]   ; its box
            [(eq? (car t) 'pair) (caddr t)]
            [else t])))
  (lambda (args)
    (let ([t (strip-opt (type (car args)))])
      ;; (a region's box by a name of its own: a style may have a box of its
      ;; own, which a method call would find first)
      (if (eq? t 'region)
          (cons (format "region_box(~a)" (plain (car args))) 99)
          (cons (format "~a~a" (tight-plain (car args))
                        (cond [(pt? t) ".y"]
                              [(eq? (car t) 'pair) ".tail"]
                              [else "[1..]"]))
                99)))))
(define-prim (cadr) (lambda (args ts)
                      (if (row? (strip-opt (car ts)))
                          (row-type (strip-opt (car ts)) 1)
                          (infer `(prim car (prim cdr ,(car args))))))
  (lambda (args)
    (let ([t (strip-opt (type (car args)))])
      (if (or (row? t) (and (pair? t) (eq? (car t) 'slice)))
          (item-text (car args) 1)
          (say* `(prim car (prim cdr ,(car args))))))))
(define-prim (cddr) (lambda (args ts)
                      (infer `(prim cdr (prim cdr ,(car args)))))
  (lambda (args) (say* `(prim cdr (prim cdr ,(car args))))))
(define-prim (list-head) (lambda (args ts) (car ts))
  (lambda (args)
    (cons (format "~a[0..~a]" (tight-plain (car args)) (say (cadr args)))
          99)))
(define-prim (list-tail) (lambda (args ts) (strip-opt (car ts)))
  (lambda (args)
    (cons (format "~a[~a..]" (tight-plain (car args)) (say (cadr args)))
          99)))
(define-prim (iota) '(slice int) (writer-of "iota"))
(define-prim (list->vector vector->list) (lambda (args ts) (car ts))
  (lambda (args) (say* (car args))))
(define-prim (reverse append apply-append)
  (lambda (args ts) (joined args ts)) #f)
(hashtable-set! prims 'apply-append
                (cons (lambda (args ts) (element (car ts))) #f))
;; The area named among a frame's or a bar's, if it is there.
(define-prim (assq) (lambda (args ts)
                      (if (equal? (strip-opt (cadr ts)) '(slice region))
                          '(opt region) 'none))
  (lambda (args) (call-text "region_named" (list (cadr args) (car args)))))
(define-prim (apply-+) (lambda (args ts) (element (car ts)))
  (writer-of "sum_of"))
(define-prim (apply-flvector) '(slice float) #f)
(define-prim (apply-max) (lambda (args ts) (element (car ts)))
  (writer-of "most_of"))

;; Whether a value is one of some: written out when they are known.
(define (one-of it values)
  (let ([t (strip-opt (type it))])
    (if (eq? (car values) 'const)
        (let ([tests (map (lambda (d)
                            (format "~a == ~a" (say-tight-as it t 8)
                                    (datum-text d t)))
                          (cadr values))])
          (cons (join-strings tests " || ") (if (null? (cdr tests)) 7 1)))
        (call-text (if (memq t '(symbol string)) "has_text" "has_int")
                   (list it values)))))
(define-prim (one-of memq memv) 'bool
  (lambda (args) (one-of (car args) (cadr args))))

(define-prim (random) (lambda (args ts) (strip-opt (car ts)))
  (lambda (args)
    (call-text (if (eq? (type (car args)) 'float) "random_float"
                   "random_int")
               args)))
(define-prim (errorf) 'none #f)
(define-prim (void) 'void (lambda (args) ""))

;; format's directives, as an Aether string's holes.
(define-prim (format) 'string
  (lambda (args)
    (let ([s (cadar args)] [out (open-output-string)])
      (let loop ([i 0] [as (cdr args)])
        (when (< i (string-length s))
          (let ([c (string-ref s i)])
            (if (not (char=? c #\~))
                (begin (put-string out (escape (string c)))
                       (loop (+ i 1) as))
                (let end ([j (+ i 1)])
                  (if (memv (string-ref s j) '(#\, #\' #\0 #\1 #\2 #\3 #\4))
                      (end (+ j 1))
                      (let ([d (substring s (+ i 1) (+ j 1))])
                        (put-string out
                          (cond
                            [(member d '("a" "s" "d"))
                             (format "${~a}" (say (car as)))]
                            [(string=? d "2,'0d")
                             (format "${pad2(~a)}" (say (car as)))]
                            [(and (= (string-length d) 3)
                                  (char=? (string-ref d 2) #\f))
                             (format "${fixed(~a, ~a)}"
                                     (say-as (car as) 'float)
                                     (string-ref d 1))]
                            [else (fail "the directive ~~~a" d)]))
                        (loop (+ j 1) (cdr as)))))))))
      (cons (format "\"~a\"" (get-output-string out)) 99))))

(define (escape s)
  (apply string-append
         (map (lambda (c)
                (case c
                  [(#\") "\\\""] [(#\\) "\\\\"] [(#\newline) "\\n"]
                  [else (string c)]))
              (string->list s))))

;; What another module provides: (name arguments result name-there).
(define (extern-of name)
  (or (find (lambda (e) (eq? (car e) name)) (info 'extern))
      (and (not (hashtable-ref globals name #f))
           (find (lambda (e) (eq? (car e) name)) drawing))))
(define drawing '())

;;; ---------------------------------------------------------- writing types

(define pair-structs '())   ; the pairs that need a struct: ((name . type) ...)

(define (type-text t)
  (cond
    [(memq t '(none nil)) "int"]
    [(symbol? t)
     (case t
       [(char) "int"] [(symbol) "string"] [(text) "byte[]"] [(ink) "Ink"]
       [(pt) "Pt"] [(font) "Font"] [(plist) "Plist"] [(win) "Frame"]
       [(region) "Region"] [(mark) "Mark"] [(menu) "Menu"]
       [(entry) "Entry"] [(sign) "Sign"] [(toast) "Toast"] [(banner) "ToastBox"]
       [else (symbol->string t)])]
    [else
     (case (car t)
       [(slice)
        (cond
          [(and (quotable?) (memq (cadr t) '(int float))) "Floats"]
          ;; there is no slice of pointers: such a list holds bare ones
          [(ref? (cadr t)) "ptr[]"]
          [else (string-append (type-text (cadr t)) "[]")])]
       [(opt) (if (bare? (cadr t)) (type-text (cadr t))
                  (string-append (type-text (cadr t)) "?"))]
       [(tuple) (format "(~a)" (join-strings (map type-text (cdr t)) ", "))]
       [(rec) (if (rec-ref? (cadr t))
                  (string-append "*" (rec-out (cadr t)))
                  (rec-out (cadr t)))]
       [(pair) (pair-struct t)]
       [(row) (row-struct t)]
       [else (fail "the type ~s" t)])]))

;; What a list of t holds: there is no slice of pointers to records, so it
;; holds bare ones.
;; Whether nothing is said in t itself: null for a record behind a pointer,
;; and "" for a symbol. Other types have an optional of their own.
(define (element-text t) (if (ref? t) "ptr" (type-text t)))
(define (as-element text t) (if (ref? t) (string-append text " as ptr") text))
(define (bare? t) (or (ref? t) (eq? t 'symbol)))
(define (none-text t)
  (cond [(ref? t) "null"] [(eq? t 'symbol) "\"\""] [else "none"]))

(define (ref? t) (and (pair? t) (eq? (car t) 'rec) (rec-ref? (cadr t))))

(define (pair-struct t) (struct-for t))
(define (row-struct t) (struct-for t))
(define (struct-for t)
  (let* ([part (lambda (t)
                 (string-append
                  (if (and (pair? t) (eq? (car t) 'opt)) "Maybe" "")
                  (camel (list->string
                          (filter char-alphabetic?
                                  (string->list (type-text t)))))))]
         [name (apply string-append (map part (cdr t)))])
    (unless (assoc name pair-structs)
      (set! pair-structs (append pair-structs (list (cons name t)))))
    name))

(define (zero-text t)
  (cond
    [(memq t '(int long char none)) "0"]
    [(eq? t 'float) "0.0"]
    [(eq? t 'bool) "false"]
    [(memq t '(string symbol)) "\"\""]
    [(eq? t 'text) "[]"]
    [(eq? t 'ink) "rgb(0)"]
    [(eq? t 'pt) "Pt { x: 0.0, y: 0.0 }"]
    [(eq? t 'region) "no_region()"]
    [(row? t)
     (format "~a { ~a }" (type-text t)
             (join-strings
              (map (lambda (t* n) (format "~a: ~a" (row-field t n)
                                          (zero-text t*)))
                   (cdr t) (iota (length (cdr t))))
              ", "))]
    [(eq? (car t) 'slice) "[]"]
    [(eq? (car t) 'opt) (none-text (cadr t))]
    [(ref? t) "null"]
    [(eq? (car t) 'rec)
     (format "~a { ~a }" (rec-out (cadr t))
             (join-strings
              (map (lambda (f) (format "~a: ~a" (snake (fld-name f))
                                       (zero-text (fld-type f))))
                   (rec-fields (cadr t)))
              ", "))]
    [(eq? (car t) 'pair)
     (format "~a { head: ~a, tail: ~a }" (pair-struct t)
             (zero-text (cadr t)) (zero-text (caddr t)))]
    [else (fail "no zero of ~s" t)]))

;;; ---------------------------------------------------- writing expressions

(define lines '())      ; what is written of the function at hand, last first
(define depth 1)
(define (line fmt . xs)
  (set! lines (cons (string-append (make-string (* 4 depth) #\space)
                                   (apply format fmt xs))
                    lines)))
(define-syntax indented
  (syntax-rules ()
    [(_ e ...) (begin (set! depth (+ depth 1)) e ...
                      (set! depth (- depth 1)))]))

(define names-taken '())
(define (fresh-name base)
  (let loop ([i 1])
    (let ([n (if (= i 1) base (format "~a~a" base i))])
      (if (member n names-taken)
          (loop (+ i 1))
          (begin (set! names-taken (cons n names-taken)) n)))))

(define (name v)
  (cond [(boxed? v)
         (format "~a.~a" (box-name (var-owner v)) (plain-name v))]
        [else (plain-name v)]))
(define (plain-name v)
  (or (var-out v)
      (let* ([n (snake (var-name v))]
             [n (if (memv (string-ref n 0) (string->list "0123456789_"))
                    (string-append "v" n) n)])
        (var-out-set! v (fresh-name n))
        (var-out v))))

(define box-names (make-eq-hashtable))
(define (box-name f)
  (or (hashtable-ref box-names f #f)
      (let ([n (fresh-name "own")]) (hashtable-set! box-names f n) n)))
(define (box-type f) (string-append (camel (fun-out f)) "Own"))
(define (box-vars f) (filter boxed? (reverse (fun-locals f))))

(define writing #f)   ; the function being written

;; The variable a new list is for, so that it is made under that name.
(define wanted #f)
(define (list-name base)
  (if wanted
      (let ([n wanted]) (set! wanted #f) n)
      (fresh-name base)))

(define (say e) (car (say* e)))

;; Returns e's text and how tightly it binds. What an expression can't
;; hold is written first, on lines of its own.
(define (say* e)
  (let ([x (say-pair e)]) (if (string? x) (cons x 99) x)))

(define (number-text d t)
  (cond
    [(eq? t 'float)
     (let ([d (inexact d)])
       (cond [(= d +inf.0) "INFINITE"]
             [(= d -inf.0) "-INFINITE"]
             [else
              (let ([s (number->string d)])
                (cond [(char=? (string-ref s 0) #\.) (string-append "0" s)]
                      [(and (> (string-length s) 1)
                            (string=? (substring s 0 2) "-."))
                       (string-append "-0" (substring s 1
                                                      (string-length s)))]
                      [else s]))]))]
    [else (number->string d)]))

(define (datum-text d t)
  (cond
    [(eq? d #f) (cond [(eq? t 'bool) "false"]
                      [(eq? t 'ink) "clear_ink()"]
                      [(and (pair? t) (eq? (car t) 'opt))
                       (none-text (cadr t))]
                      [else "none"])]
    [(eq? d #t) "true"]
    [(and (pair? t) (eq? (car t) 'opt)) (datum-text d (cadr t))]
    [(number? d)
     (case t
       [(ink) (format "rgb(0x~a)" (hex6 d))]
       [(float) (number-text d 'float)]
       [else (if (and (exact? d) (> d #xffff) (<= d #xffffff))
                 (number-text d 'int)
                 (number-text d t))])]
    [(char? d) (if (memq t '(symbol string))
                   (format "\"~a\"" (escape (string d)))
                   (format "~a /* ~a */" (char->integer d) d))]
    [(string? d) (format "\"~a\"" (escape d))]
    [(symbol? d) (case t
                   [(ink) (format "ink(\"~a\")" d)]
                   [(font) (format "font(\"~a\")" d)]
                   [else (format "\"~a\"" d)])]
    [(eq? t 'plist) (list-literal d)]
    [(eq? t 'mark) (format "mark_~a(~a)" (car d)
                           (number-text (cdr d) 'float))]
    [(eq? t 'pt) (format "Pt { x: ~a, y: ~a }" (number-text (car d) 'float)
                         (number-text (cdr d) 'float))]
    [(and (pair? t) (eq? (car t) 'pair))
     (format "~a { head: ~a, tail: ~a }" (pair-struct t)
             (datum-text (car d) (cadr t)) (datum-text (cdr d) (caddr t)))]
    [(or (list? d) (vector? d))
     (let* ([et (cadr t)] [xs (if (vector? d) (vector->list d) d)]
            [maker (case et [(int char) "ints"] [(float) "floats"]
                     [(string symbol) "strings"] [(pt) "points"]
                     [else #f])])
       (if (and maker (pair? xs))
           (format "~a([~a])" maker
                   (join-strings (map (lambda (x) (datum-text x et)) xs)
                                 ", "))
           (let ([v (fresh-name "items")])
             (line "~a = make([]~a, 0)" v (element-text et))
             (for-each (lambda (x) (line "~a.push(~a)" v (datum-text x et)))
                       xs)
             v)))]
    [else (fail "the value ~s as ~s" d t)]))

(define (hex6 n)
  (let ([s (string-downcase (number->string n 16))])
    (string-append (make-string (max 0 (- 6 (string-length s))) #\0) s)))

(define (list-literal d)
  (let loop ([d d] [ks '()] [vs '()])
    (if (null? d)
        (format "plist([~a], [~a])" (join-strings (reverse ks) ", ")
                (join-strings (reverse vs) ", "))
        (loop (cddr d) (cons (format "\"~a\"" (car d)) ks)
              (cons (number-text (case (cadr d) [(#t) 1] [(#f) 0]
                                         [else (cadr d)])
                                       'float)
                          vs)))))

(define (say-pair e)
  (case (car e)
    [(const) (let ([t (datum-type (cadr e))])
               (if (eq? t 'void) "" (datum-text (cadr e) (point t))))]
    [(var) (name (cadr e))]
    [(not) (say-not (cadr e))]
    [(and or)
     (if (and (eq? (type e) 'bool) (for-all simple? (cdr e)))
         (let ([level (if (eq? (car e) 'and) 2 1)])
           (cons (join-strings
                  (map (lambda (a) (say-test a (+ level 1))) (cdr e))
                  (if (eq? (car e) 'and) " && " " || "))
                 level))
         (say-hoisted e))]
    [(if)
     (if (and (simple? e) (not (eq? (type e) 'void)))
         (let ([t (type e)])
           (cons (say-choice e t) 0))
         (say-hoisted e))]
    [(call) (say-call e)]
    [(field) (say-field (cadr e) (cddr e))]
    [(extern)
     (let* ([x (cadr e)] [args (cddr e)]
            [texts (let loop ([ts (cadr x)] [as args])
                     (if (null? as) '()
                         (cons (say-as (car as) (if (pair? ts) (car ts)
                                                    (fail "~s: too many"
                                                          (car x))))
                               (loop (if (and (pair? ts) (pair? (cdr ts))
                                             (eq? (cadr ts) '...))
                                        ts
                                        (cdr ts))
                                     (cdr as)))))])
       (case (caddr x)
         [(keyed)
          (let* ([t (keyed-type x args)]
                 [s (format "~a~a(~a)" (list-ref x 4)
                            (if (memq t '(font symbol ink))
                                (format "_~a" t) "")
                            (join-strings texts ", "))])
            (case t
              [(bool) (cons (string-append s " != 0.0") 7)]
              [(int) (cons (string-append s " as int") 12)]
              [else s]))]
         [(stops)
           ;; a gradient, its stops chained onto its line or circle
           (let ([n (list-ref x 4)])
             (format "~a(~a)~a" (list-ref x 5)
                     (join-strings (list-head texts n) ", ")
                     (apply string-append
                            (map (lambda (s)
                                   (format ".~a(~a)"
                                           (if (> (length x) 6)
                                               (list-ref x 6) "stop")
                                           s))
                                 (list-tail texts n)))))]
         [else
          (format "~a(~a)" (if (> (length x) 4) (list-ref x 4)
                                (snake (car x)))
                   (join-strings texts ", "))]))]
    [(prim) (say-prim e)]
    [(values)
     (cons (format "(~a)" (join-strings (map say (cdr e)) ", ")) 99)]
    [else (say-hoisted e)]))

;; A pair of numbers is a point, unless both are whole.
(define (point? a b)
  (and (numeric? a) (numeric? b) (or (eq? a 'float) (eq? b 'float))))
(define (mark? a b) (and (eq? a 'symbol) (or (eq? b 'ink) (numeric? b))))
(define (point t)
  (cond [(not (pair? t)) t]
        [(and (eq? (car t) 'pair) (mark? (cadr t) (caddr t))) 'mark]
        [(and (eq? (car t) 'pair) (point? (cadr t) (caddr t))) 'pt]
        [(eq? (car t) 'rec) t]
        [else (cons (car t) (map point (cdr t)))]))

(define datum-type-raw datum-type)
(set! datum-type (lambda (d) (point (datum-type-raw d))))

(define (say-not e)
  (let ([t (type e)])
    (cond
      [(memq (car e) '(not)) (say-test (cadr e) 0)]
      [(and (pair? t) (eq? (car t) 'opt))
       (cons (format "~a == ~a" (tight e 8) (none-text (cadr t))) 7)]
      [(and (eq? (car e) 'prim)
            (memq (cadr e) '(= fx= fl= char=? eq? eqv?))
            (not (and (pair? (strip-opt (type (caddr e)))))))
       ((compare "!=") (cddr e))]
      [else (cons (string-append "!" (tight e 12)) 12)])))

;; e as a condition: #f is false, and all else true.
(define (say-test e level)
  (let ([t (type e)])
    (let ([x (cond
               [(and (pair? t) (eq? (car t) 'opt))
                (cons (format "~a != ~a" (tight e 8)
                              (none-text (cadr t)))
                      7)]
               [(eq? t 'bool) (say* e)]
               [(eq? t 'nil) (cons "false" 99)]
               [else (fail "a test of ~s" t)])])
      (if (< (cdr x) level) (format "(~a)" (car x)) (car x)))))

(define (say-choice e t)
  (format "if ~a { ~a } else ~a" (say-test (cadr e) 0) (say-as (caddr e) t)
          (if (eq? (car (cadddr e)) 'if)
              (say-choice (cadddr e) t)
              (format "{ ~a }" (say-as (cadddr e) t)))))

(define (say-hoisted e)
  (let ([v (fresh-name "it")] [t (type e)])
    (say-into e v t)
    v))

(define (say-into e v t)
  (if (and (makes-list? e) (equal? (type e) t))
      (begin (set! wanted v) (put e (list 'store v t)) (set! wanted #f))
      (say-slowly-into e v t)))
(define (say-slowly-into e v t)
  (line "let ~a: ~a = ~a" v (type-text t) (zero-text t))
  (put e (list 'store v t)))

(define (say-as e t) (car (say-as* e t)))
(define (say-tight-as e t level)
  (let ([x (say-as* e t)])
    (if (< (cdr x) level) (format "(~a)" (car x)) (car x))))

;; Returns e's text as a value of type t.
(define (say-as* e t)
  (let ([from (type e)])
    (cond
      [(eq? (car e) 'const) (cons (datum-text (cadr e) (point t)) 99)]
      [(equal? from t) (say* e)]
      [(and (eq? (car e) 'values) (pair? t) (eq? (car t) 'tuple))
       (cons (format "(~a)" (join-strings (map say-as (cdr e) (cdr t)) ", "))
             99)]
      [(and (eq? (car e) 'if) (simple? e))
       (cons (say-choice e t) 0)]
      [(and (pair? from) (eq? (car from) 'opt)
            (not (and (pair? t) (eq? (car t) 'opt))))
       (if (bare? (cadr from))
           (convert (say* e) (cadr from) t)
           (convert (cons (string-append (tight e 99) "!") 99)
                    (cadr from) t))]
      [(and (eq? (car e) 'prim) (eq? (cadr e) 'list) (null? (cddr e)))
       (cons "[]" 99)]
      [(and (eq? (car e) 'prim) (memq (cadr e) list-makers)
            (or (eq? from 'pt)
                (memq from '(mark region))
                (and (pair? from) (memq (car from) '(slice pair row)))))
       (cons (say-list e t) 99)]
      [else (convert (say* e) from t)])))

(define (convert x from t)
  (define (tightly level)
    (if (< (cdr x) level) (format "(~a)" (car x)) (car x)))
  (cond
    [(or (equal? from t) (eq? from 'none)) x]
    [(and (pair? t) (eq? (car t) 'opt)) (convert x from (cadr t))]
    [(and (numeric? from) (numeric? t) (quotable?))
     (cons (format "~a(~a)" (if (eq? t 'float) "float_of" "int_of") (car x))
           99)]
    [(and (numeric? from) (numeric? t))
     (cons (format "~a as ~a" (tightly 12) t) 12)]
    [(and (eq? t 'ink) (eq? from 'int))
     (cons (format "rgb(~a)" (car x)) 99)]
    [(and (eq? t 'ink) (eq? from 'symbol))
     (cons (format "ink(~a)" (car x)) 99)]
    [(and (eq? t 'font) (eq? from 'symbol))
     (cons (format "font(~a)" (car x)) 99)]
    [(and (memq from '(string symbol)) (memq t '(string symbol))) x]
    [(and (eq? from 'char) (eq? t 'int)) x]
    [(and (eq? from 'text) (eq? t 'string)) x]
    [(and (eq? from 'string) (eq? t 'text)) x]
    [(and (pair? from) (pair? t) (eq? (car from) 'slice)
          (equal? (type-text from) (type-text t)))
     x]
    [(equal? from '(slice none)) x]
    [else (fail "~a is ~s, not ~s" (car x) from t)]))

;; Arithmetic whose steps may pass 32 bits, in longs.
(define (say-wide e)
  (define (wide e)
    (case (car e)
      [(prim)
       (case (cadr e)
         [(* fx* + fx+)
          (format "~a ~a ~a" (wide (caddr e))
                  (if (memq (cadr e) '(* fx*)) "*" "+")
                  (let ([b (cadddr e)])
                    (if (eq? (car b) 'const) (say b) (wide b))))]
         [else (say-tight-as e 'long 12)])]
      [(const) (say e)]
      [else (say-tight-as e 'long 12)]))
  (let ([s (wide e)]) (format "(~a)" s)))

(define (say-call e)
  (let* ([f (cadr e)]
         [args (map (lambda (a v) (say-as a (var-type v))) (cddr e)
                    (fun-params f))])
    (cons (format "~a(~a)" (fun-out f)
                  (join-strings (append (map capture-argument
                                             (capture-parts f))
                                        args)
                                ", "))
          99)))

;; What a procedure inside another is handed besides its arguments: the
;; variables it uses that never change, and the boxes of those that do.
(define (capture-parts f)
  (let loop ([vs (fun-captures f)] [boxes '()] [plain '()])
    (cond
      [(null? vs) (append (reverse boxes) (reverse plain))]
      [(boxed? (car vs))
       (let ([o (var-owner (car vs))])
         (loop (cdr vs) (if (memq o boxes) boxes (cons o boxes)) plain))]
      [else (loop (cdr vs) boxes (cons (car vs) plain))])))
(define (capture-argument c)
  (if (fun? c)
      (if (eq? c writing) (string-append "&" (box-name c)) (box-name c))
      (name c)))
(define (capture-parameter c)
  (if (fun? c)
      (format "~a: *~a" (box-name c) (box-type c))
      (format "~a: ~a" (plain-name c) (type-text (var-type c)))))

(define (say-field a args)
  (let ([r (cadr a)])
    (case (car a)
      [(make)
       (let ([texts (map (lambda (x f) (say-as x (fld-type f))) args
                         (rec-fields r))])
         (if (rec-ref? r)
             (format "new_~a(~a)" (snake (short-name (rec-name r)))
                     (join-strings texts ", "))
             (format "~a { ~a }" (rec-out r)
                     (join-strings
                      (map (lambda (f x)
                             (format "~a: ~a" (snake (fld-name f)) x))
                           (rec-fields r) texts)
                      ", "))))]
      [(tagged)
       (let ([given (map cons (cadddr a) args)])
         (format "~a { ~a }" (rec-out r)
                 (join-strings
                  (map (lambda (f)
                         (format "~a: ~a" (snake (fld-name f))
                                 (cond
                                   [(eq? (fld-name f) 'kind) (caddr a)]
                                   [(assq f given)
                                    => (lambda (g)
                                         (say-as (cdr g) (fld-type f)))]
                                   [else (zero-text (fld-type f))])))
                       (rec-fields r))
                  ", ")))]
      [(is)
       (unless (caddr a) (fail "a test for the record ~a" (rec-name r)))
       (cons (format "~a.kind == ~a"
                     (say-tight-as (car args) (rec-type r) 99) (caddr a))
             7)]
      [(get)
       (format "~a.~a" (say-tight-as (car args) (rec-type r) 99)
               (snake (fld-name (caddr a))))]
      [(set)
       (cons (format "~a.~a = ~a" (say-tight-as (car args) (rec-type r) 99)
                     (snake (fld-name (caddr a)))
                     (say-as (cadr args) (fld-type (caddr a))))
             0)])))

(define list-makers
  '(list vector flvector box make-vector make-fxvector make-flvector
    make-bytevector cons cons* reverse append apply-append apply-flvector))
(define (say-prim e)
  (let ([op (cadr e)] [args (cddr e)])
    (cond
      [(memq op list-makers) (say-list e (type e))]
      [(eq? op 'errorf)
       (line "panic(\"~a\")"
             (escape (let ([s (cadar args)])
                       (if (string-suffix? " ~s" s)
                           (substring s 0 (- (string-length s) 3))
                           s))))
       ""]
      [else ((cdr (prim-of op)) args)])))

;; Writes a new list or vector, or a pair, and returns its name.
(define (say-list e t)
  (define op (cadr e))
  (define args (cddr e))
  (define t* (strip-opt t))
  (define (fresh) (list-name (if (memq op '(make-vector make-fxvector
                                             make-flvector make-bytevector))
                                  "room" "items")))
  (define (push! v x)
    (line "~a.push(~a)" v
          (as-element (say-as x (cadr t*)) (cadr t*))))
  (define (push-all! v x)
    (let ([s (say-as x t*)] [i (fresh-name "one")])
      (unless (string=? s "[]")
        (line "for ~a in ~a { ~a.push(~a) }" i s v i))))
  (cond
    [(and (memq op '(cons cons*)) (eq? t* 'pt))
     (format "Pt { x: ~a, y: ~a }" (say-as (car args) 'float)
             (say-as (cadr args) 'float))]
    [(and (eq? op 'cons) (eq? t* 'mark))
     (format "mark_~a(~a)" (cadar args)
             (say-as (cadr args) (if (eq? (cadar args) 'ink) 'ink 'float)))]
    [(and (eq? op 'list) (row? t*)) (row-text t* args)]
    [(and (eq? op 'cons) (eq? t* 'region))
     (format "region_of(~a, ~a)" (say (car args)) (say (cadr args)))]
    [(and (memq op '(cons cons*)) (eq? (car t*) 'pair))
     (format "~a { head: ~a, tail: ~a }" (pair-struct t*)
             (say-as (car args) (cadr t*))
             (say-as (if (null? (cddr args)) (cadr args)
                         (cons* 'prim 'cons* (cdr args)))
                     (caddr t*)))]
    [(memq op '(make-vector make-fxvector make-flvector make-bytevector))
     (let ([n (say (car args))] [v (fresh)])
       (line "~a = make([]~a, ~a)" v (element-text (cadr t*)) n)
       (unless (or (null? (cdr args)) (zero-const? (cadr args)))
         (let ([i (fresh-name "k")] [x (say-as (cadr args) (cadr t*))])
           (line "for (~a = 0; ~a < ~a.len; ~a++) { ~a[~a] = ~a }"
                 i i v i v i x)))
       v)]
    [else
     (let ([v (fresh)])
       (line "~a = make([]~a, 0)" v
             (element-text (cadr t*)))
       (case op
         [(list vector flvector box) (for-each (lambda (x) (push! v x)) args)]
         [(cons) (push! v (car args)) (push-all! v (cadr args))]
         [(cons* apply-flvector)
          (let loop ([as args])
            (if (null? (cdr as))
                (push-all! v (car as))
                (begin (push! v (car as)) (loop (cdr as)))))]
         [(append) (for-each (lambda (x) (push-all! v x)) args)]
         [(apply-append)
          (let ([row (fresh-name "row")] [one (fresh-name "one")])
            (line "for ~a in ~a {" row (say (car args)))
            (indented (line "for ~a in ~a { ~a.push(~a) }" one row v one))
            (line "}"))]
         [(reverse)
          (let* ([s (say-as (car args) t*)] [i (fresh-name "k")]
                 ;; what is worked out is worked out once
                 [s (if (eq? (caar args) 'call)
                        (let ([v (fresh-name "back")]) (line "~a = ~a" v s) v)
                        s)])
            (line "for (~a = ~a.len - 1; ~a >= 0; ~a--) { ~a.push(~a[~a]) }"
                  i s i i v s i))])
       v)]))

(define (zero-const? e)
  (and (eq? (car e) 'const) (memv (cadr e) '(0 0.0)) #t))

;; Whether e can be written inside another expression, with no line of its
;; own before it.
(define (simple? e)
  (case (car e)
    [(const) (let ([d (cadr e)])
               (or (not (or (pair? d) (vector? d))) (plist? d)
                   (memq (point (datum-type-raw d)) '(pt mark))))]
    [(var) #t]
    [(not) (simple? (cadr e))]
    [(if) (and (for-all simple? (cdr e))
               (not (exists (lambda (b) (memq (type b) '(void none)))
                            (cddr e))))]
    [(and or) (and (for-all simple? (cdr e)) (eq? (type e) 'bool))]
    [(call extern field) (for-all simple? (cddr e))]
    [(prim)
     (and (for-all (lambda (a)
                     (or (simple? a)
                         ;; a list only looked in is written as tests
                         (and (memq (cadr e) '(one-of memq memv))
                              (eq? (car a) 'const))))
                   (cddr e))
          (case (cadr e)
            [(cons cons*)
             (let ([t (strip-opt (type e))])
               (or (memq t '(pt mark)) (and (pair? t) (eq? (car t) 'pair))))]
            [(list) (or (null? (cddr e)) (row? (strip-opt (type e))))]
            [(vector flvector box make-vector make-fxvector make-flvector
              make-bytevector reverse append apply-append apply-flvector
              errorf vector-set! string-set! set-box! fx-set! fl-set! void)
             #f]
            [else #t]))]
    [else #f]))

;;; ------------------------------------------------------ writing statements
;;; `put` writes e, and what becomes of its value is `to`: return, ignore,
;;; (store name type), or (out L to), which leaves loop L once it is there.

(define loops '())   ; the loops around, innermost first; a `for` is #f

(define (finish to)
  (when (and (pair? to) (eq? (car to) 'out))
    (leave-loop (cadr to))))
(define (leave-loop l)
  (line "break~a" (label-for l)))
(define (label-for l)
  (if (eq? l (car loops)) ""
      (begin
        (unless (loop-label l)
          (loop-label-set! l (fresh-name "around")))
        (string-append " " (loop-label l)))))
(define (returns-value?) (not (memq (fun-ret writing) '(void none))))

;; Whether e never comes back: it goes round a loop or leaves.
(define (gone? e) (memq (car e) '(recur leave)))

;; Whether e may end by going round a loop.
(define (goes-round? e)
  (case (car e)
    [(recur) #t]
    [(if) (or (goes-round? (caddr e)) (goes-round? (cadddr e)))]
    [(seq let letv and or) (goes-round? (car (last-pair e)))]
    [(loop) (goes-round? (caddr e))]
    [else #f]))

(define (put e to)
  (case (car e)
    [(seq)
     (let loop ([es (cdr e)])
       (if (null? (cdr es))
           (put (car es) to)
           (begin (put (car es) 'ignore) (loop (cdr es)))))]
    [(let)
     (for-each (lambda (b) (bind! (car b) (cdr b))) (cadr e))
     (put (caddr e) to)]
    [(letv)
     (let* ([vars (cadr e)] [t (type (caddr e))]
            [temps (map (lambda (v) (if (or (boxed? v)
                                            (not (used? v (cadddr e))))
                                        (fresh-name "_got")
                                        (plain-name v)))
                        vars)])
       (line "~a = ~a" (join-strings temps ", ") (say (caddr e)))
       (for-each (lambda (v n)
                   (when (boxed? v) (line "~a = ~a" (name v) n)))
                 vars temps)
       (put (cadddr e) to))]
    [(set!)
     (let ([v (cadr e)])
       (line "~a = ~a" (name v) (say-as (caddr e) (var-type v)))
       (finish-void to))]
    [(if) (put-if e to)]
    [(and)
     (if (and (simple? e) (not (eq? to 'ignore)))
         (put-value e to)
         (if (null? (cdr e))
             (put '(const #t) to)
             (if (null? (cddr e))
                 (put (cadr e) to)
                 (put (list 'if (cadr e) (cons 'and (cddr e)) '(const #f))
                      to))))]
    [(or)
     (if (simple? e)
         (put-value e to)
         (if (null? (cddr e))
             (put (cadr e) to)
             (let ([v (new-var 'got #f)] [t (type (cadr e))])
               (var-type-set! v t)
               (bind! v (cadr e))
               (put (list 'if (list 'var v) (list 'var v)
                          (cons 'or (cddr e)))
                    to))))]
    [(loop)
     (let* ([l (cadr e)] [b (caddr e)])
       (if (and (eq? (car b) 'if) (equal? (cadddr b) nothing)
                (simple? (cadr b))
                (or (eq? to 'ignore)
                    (and (eq? to 'return) (not (returns-value?)))))
           ;; it goes round while a test holds, and gives nothing
           (put-loop l
             (lambda () (line "while ~a {" (say-test (cadr b) 0)))
             (lambda () (put (caddr b) (list 'out l 'ignore))))
           (put-loop l
             (lambda () (line "while true {"))
             (lambda ()
               (put b (if (eq? to 'return) 'return (list 'out l to)))))))]
    [(recur) (put-recur (cadr e) (cddr e))]
    [(leave) (line "return ~a" (say-as (cadr e) (fun-ret writing)))]
    [(do) (put-do e) (put (list-ref e 4) to)]
    [(each) (put-each e to)]
    [(with)
     (let ([word (case (cadr e)
                   [(with-translation) "shift"] [(with-scale) "scale"]
                   [(with-turn) "turn"] [(with-clip) "clip"])])
       (line "push_~a(~a)" word
             (join-strings (map (lambda (a) (say-as a 'float)) (caddr e))
                           ", "))
       (put (cadddr e) 'ignore)
       (line "pop_frame()")
       (finish-void to))]
    [else (put-value e to)]))

(define (finish-void to)
  (cond [(eq? to 'return) (unless (returns-value?) (line "return"))]
        [else (finish to)]))

(define (put-value e to)
  (let ([t (type e)] [dest (inner* to)])
    (cond
      [(equal? e nothing) (finish-void to)]
      [(and (eq? (car e) 'prim) (eq? (cadr e) 'errorf)) (say e)]
      [(eq? t 'void)
       (let ([s (say e)]) (unless (string=? s "") (line "~a" s)))
       (finish-void to)]
      [(eq? dest 'return)
       (if (returns-value?)
           (line "return ~a" (say-as e (fun-ret writing)))
           (begin (put-value e 'ignore) (line "return")))]
      [(eq? dest 'ignore)
       (when (memq (car e) '(call extern prim field))
         (let ([s (say e)])
           (when (memq (car e) '(call extern)) (line "~a" s))))
       (finish to)]
      [else
       (line "~a = ~a" (cadr dest) (say-as e (caddr dest)))
       (finish to)])))
(define (inner* to)
  (if (and (pair? to) (eq? (car to) 'out)) (inner* (caddr to)) to))

(define (used? v e)
  (let look ([e e])
    (cond [(eq? e v) #t]
          [(fun? e) (memq v (fun-captures e))]
          [(pair? e) (or (look (car e)) (look (cdr e)))]
          [else #f])))

;; Whether e is a new list, which can be made under its variable's name.
(define (makes-list? e)
  (case (car e)
    [(prim) (and (memq (cadr e) list-makers)
                 (let ([t (strip-opt (type e))])
                   (and (pair? t) (eq? (car t) 'slice))))]
    [(each) (and (memq (cadr e) '(map vector-map filter)) #t)]
    [else #f]))

(define (bind! v e)
  (cond
    [(boxed? v) (if (simple? e)
                    (line "~a = ~a" (name v) (say-as e (var-type v)))
                    (put e (list 'store (name v) (var-type v))))]
    [(makes-list? e)
     (let ([n (plain-name v)] [t (var-type v)])
       (set! wanted n)
       (if (eq? (car e) 'each)
           (put e (list 'store n t))
           (let ([s (say-as e t)])
             (unless (string=? s n)
               (line "let ~a: ~a = ~a" n (type-text t) s))))
       (set! wanted #f))]
    [(or (simple? e) (memq (car e) '(prim const values)))
     (let* ([t (var-type v)] [s (say-as e t)])
       (cond
         ;; a choice too long for a line is an if of its own
         [(and (eq? (car e) 'if) (> (string-length s) 90))
          (say-into e (plain-name v) t)]
         [(and (equal? (natural e) t) (not (string=? s "[]")))
          (line "~a = ~a" (plain-name v) s)]
         [else
          (line "let ~a: ~a = ~a" (plain-name v) (type-text t) s)]))]
    [else (say-into e (plain-name v) (var-type v))]))

;; The type Aether gives e's text by itself.
(define (natural e)
  (let ([t (type e)])
    (cond [(eq? (car e) 'const) (if (memq t '(nil none)) 'unknown t)]
          ;; what is known to be there, inside a test of it, is no optional
          [(and (eq? (car e) 'var) (pair? t) (eq? (car t) 'opt)
                (not (bare? (cadr t))))
           'unknown]
          [else t])))

(define (put-if e to)
  (let ([a (caddr e)] [b (cadddr e)])
    (cond
      [(and (simple? e) (not (eq? (type e) 'void)) (not (eq? to 'ignore))
            (not (eq? to 'return)) (short? a) (short? b)
            (< (string-length (say e)) 90))
       (put-value e to)]
      [else
       (let ([test (say-test (cadr e) 0)] [none? (equal? b nothing)])
         (cond
           ;; going round again with nothing changed: only the rest is left
           [(and (stays? a) (not (goes-back? to)))
            (line "if ~a {" (say (list 'not (cadr e))))
            (indented (put b to))
            (line "}")]
           ;; nothing to do where nothing is wanted
           [(and none? (memq (inner* to) '(ignore))
                 (not (and (pair? to) (eq? (car to) 'out))))
            (line "if ~a {" test)
            (indented (put a to))
            (line "}")]
           [(and (eq? to 'return) none? (not (returns-value?)))
            (line "if ~a {" test)
            (indented (put a 'ignore))
            (line "}")]
           [(and (eq? to 'return) (not (goes-round? a)))
            (line "if ~a {" test)
            (indented (put a to)
                      ;; what follows is only for when the test fails
                      (when (and (not (returns-value?)) (runs-on? a))
                        (line "return")))
            (line "}")
            (put b to)]
           [else
            (line "if ~a {" test)
            (indented (put a to))
            (put-else b to)]))])))

;; Whether what is written of e, in a procedure that gives nothing, may end
;; without a return: it ends in an if with nothing to do otherwise, or in a
;; loop that a test ends.
(define (runs-on? e)
  (case (car e)
    [(if) (or (equal? (cadddr e) nothing)
              (runs-on? (caddr e)) (runs-on? (cadddr e)))]
    [(seq let letv) (runs-on? (car (last-pair e)))]
    [(loop) #t]
    [(or and) #t]
    [else #f]))

;; Whether e goes round the innermost loop with nothing changed.
(define (stays? e)
  (and (eq? (car e) 'recur) (eq? (cadr e) (car loops))
       (for-all (lambda (v a) (equal? a (list 'var v)))
                (loop-vars (cadr e)) (cddr e))))
(define (goes-back? to) (eq? to 'ignore))

(define (short? e) (memq (car e) '(const var prim field call extern not)))

(define (put-else b to)
  (let ([mark lines])
    (cond
      [(and (eq? (car b) 'if) (simple? (cadr b))
            (not (equal? (cadddr b) nothing)))
       (line "} else if ~a {" (say-test (cadr b) 0))
       (indented (put (caddr b) to))
       (put-else (cadddr b) to)]
      [else
       (line "} else {")
       (let ([mark lines])
         (indented (put b to))
         (when (eq? lines mark) (set! lines (cdr lines))))
       (line "}")])))

(define (put-loop l open body)
  (let ([mark lines])
    (set! loops (cons l loops))
    (open)
    (let ([head lines])
      (indented (body))
      (when (and l (loop-label l))
        ;; the label goes before the loop's first word
        (let* ([h (car head)] [k (* 4 depth)])
          (set-car! head (string-append (substring h 0 k) (loop-label l)
                                        ": " (substring h k
                                                        (string-length h)))))))
    (line "}")
    (set! loops (cdr loops))))

(define (put-recur l args)
  (let* ([vars (loop-vars l)]
         [moves (filter (lambda (m)
                          (not (and (eq? (car (cdr m)) 'var)
                                    (eq? (cadr (cdr m)) (car m)))))
                        (map cons vars args))])
    (put-moves moves)
    (unless (eq? l (car loops))
      (line "continue~a" (label-for l)))))

;; Assigns each variable its new value, all of them at once: first those
;; whose old value no other move needs; where each needs another's, one is
;; worked out beforehand.
(define (put-moves moves)
  (let loop ([ms moves])
    (unless (null? ms)
      (let ([free (find (lambda (m)
                          (not (exists (lambda (n)
                                         (and (not (eq? n m))
                                              (pair? (cdr n))
                                              (used? (car m) (cdr n))))
                                       ms)))
                        ms)])
        (cond
          [free
           (let* ([v (car free)] [e (cdr free)] [t (var-type v)])
             (cond [(string? e) (line "~a = ~a" (name v) e)]
                   [(or (simple? e) (eq? (car e) 'prim))
                    (line "~a = ~a" (name v) (say-as e t))]
                   [else (put e (list 'store (name v) t))])
             (loop (remq free ms)))]
          [else
           (let* ([m (find (lambda (m) (pair? (cdr m))) ms)]
                  [v (car m)] [t (var-type v)]
                  [n (fresh-name (format "next_~a" (plain-name v)))])
             (if (simple? (cdr m))
                 (line "~a = ~a" n (say-as (cdr m) t))
                 (say-into (cdr m) n t))
             (loop (cons (cons v n) (remq m ms))))])))))

(define (put-do e)
  (let* ([l (cadr e)] [bs (caddr e)] [test (cadddr e)] [body (list-ref e 5)]
         [counts (and (= (length bs) 1) (simple? test)
                      (counting (car bs) test))])
    (cond
      [counts
       (put-loop l
         (lambda ()
           (let ([v (plain-name (caar bs))])
             (line "for (~a = ~a; ~a; ~a) {" v
                   (say-as (cadar bs) (var-type (caar bs)))
                   (car counts) (cdr counts))))
         (lambda () (put body 'ignore)))]
      [else
       (for-each (lambda (b) (bind! (car b) (cadr b))) bs)
       (let ([simple-test? (simple? test)])
         (put-loop l
           (lambda ()
             (line "while ~a {" (if simple-test?
                                    (say (list 'not test))
                                    "true")))
           (lambda ()
             (unless simple-test?
               (line "if ~a { break }" (say-test test 0)))
             (put body 'ignore)
             (put-moves (map (lambda (b) (cons (car b) (cddr b)))
                             (filter cddr bs))))))])))

;; A `do` that counts: returns its condition and its step, or #f.
(define (counting b test)
  (let* ([v (car b)] [step (cddr b)]
         [up (and step (eq? (car step) 'prim)
                  (memq (cadr step) '(+ fx+ - fx-))
                  (equal? (caddr step) (list 'var v))
                  (eq? (car (cadddr step)) 'const)
                  (cadr (cadddr step)))])
    (and up (not (boxed? v)) (memq (var-type v) '(int long))
         (eq? (car test) 'prim)
         (let* ([down? (memq (cadr step) '(- fx-))]
                [op (case (cadr test)
                      [(= fx=) (if down? ">" "<")]
                      [(> fx>) "<="] [(>= fx>=) "<"]
                      [(<= fx<=) ">"] [(< fx<) ">="]
                      [else #f])])
           (and op
                (cons (car ((compare op) (cddr test)))
                      (cond [(and (= up 1) down?)
                             (format "~a--" (plain-name v))]
                            [(= up 1) (format "~a++" (plain-name v))]
                            [else (format "~a ~a= ~a" (plain-name v)
                                          (if down? "-" "+") up)])))))))

;; The loops over lists: for-each, map, filter, fold-left and the rest.
(define (put-each e to)
  (let* ([how (cadr e)] [lam (caddr e)] [vars (cadr lam)] [body (caddr lam)]
         [lists (cdddr e)] [t (type e)])
    (define (over vars lists each)
      ;; opens the loop, binds vars to the elements, and closes it
      (let ([counted (and (eq? (caar lists) 'prim)
                          (eq? (cadar lists) 'iota) (null? (cdr lists)))])
        (cond
          [counted
           (let ([n (say (caddar lists))] [v (plain-name (car vars))])
             (put-loop #f
               (lambda () (line "for (~a = 0; ~a < ~a; ~a++) {" v v n v))
               each))]
          [(null? (cdr lists))
           (let* ([s (say-tight-as (car lists) (strip-opt (type (car lists)))
                                   99)]
                  [v (car vars)]
                  [ref (ref? (element (type (car lists))))]
                  [plain? (and (not ref) (not (boxed? v))
                               (equal? (var-type v)
                                       (element (type (car lists)))))]
                  [n (if plain? (plain-name v) (fresh-name "each"))])
             (put-loop #f
               (lambda () (line "for ~a in ~a {" n s))
               (lambda ()
                 (unless plain?
                   (line "~a = ~a" (name v)
                         (if ref
                             (format "~a as ~a" n (type-text (var-type v)))
                             (car (convert (cons n 99)
                                           (element (type (car lists)))
                                           (var-type v))))))
                 (each))))]
          [else
           (let ([ss (map (lambda (l)
                            ;; asked for once, before the loop
                            (if (eq? (car l) 'var)
                                (tight-plain l)
                                (let ([n (fresh-name "items")])
                                  (line "~a = ~a" n (plain l))
                                  n)))
                          lists)]
                 [i (fresh-name "k")])
             (put-loop #f
               (lambda () (line "for (~a = 0; ~a < ~a.len; ~a++) {" i i
                                (car ss) i))
               (lambda ()
                 (for-each
                  (lambda (v s l)
                    (line "~a = ~a" (name v)
                          (car (convert (cons (format "~a[~a]" s i) 99)
                                        (element (type l)) (var-type v)))))
                  vars ss lists)
                 (each))))])))
    (case how
      [(for-each vector-for-each)
       (over vars lists (lambda () (put body 'ignore)))
       (finish-void to)]
      [(map vector-map)
       (let ([v (list-name "items")] [et (cadr t)])
         (line "~a = make([]~a, 0)" v (element-text et))
         (over vars lists
           (lambda ()
             (if (or (simple? body) (memq (car body) '(let seq values)))
                 (put-push body v et)
                 (put-push body v et))))
         (put-named v t to))]
      [(filter)
       (let ([v (list-name "items")])
         (line "~a = make([]~a, 0)" v (element-text (cadr t)))
         (if (effects? body)
             ;; Chez's filter asks of its list's items in an order of its
             ;; own, which shows when the asking does something
             (let ([s (say-tight-as (car lists) t 99)]
                   [keep (fresh-name "keep")] [k (fresh-name "k")]
                   [k2 (fresh-name "k")] [n (plain-name (car vars))])
               (line "~a = make([]bool, ~a.len)" keep s)
               (put-loop #f
                 (lambda () (line "for ~a in chez_order(~a.len) {" k s))
                 (lambda ()
                   (line "~a = ~a[~a]" n s k)
                   (line "~a[~a] = ~a" keep k (say-test body 0))))
               (line "for (~a = 0; ~a < ~a.len; ~a++) {" k2 k2 s k2)
               (indented (line "if ~a[~a] { ~a.push(~a[~a]) }" keep k2 v s
                               k2))
               (line "}"))
             (over vars lists
               (lambda ()
                 (line "if ~a { ~a.push(~a) }" (say-test body 0) v
                       (as-element (name (car vars)) (cadr t))))))
         (put-named v t to))]
      [(find)
       (let ([v (fresh-name "found")])
         (line "let ~a: ~a = ~a" v (type-text t) (zero-text t))
         (over vars lists
           (lambda ()
             (line "if ~a {" (say-test body 0))
             (indented (line "~a = ~a" v (name (car vars))) (line "break"))
             (line "}")))
         (put-named v t to))]
      [(exists for-all)
       (let ([v (fresh-name "all")] [any? (eq? how 'exists)])
         (line "~a = ~a" v (if any? "false" "true"))
         (over vars lists
           (lambda ()
             (line "if ~a {" (if any? (say-test body 0)
                                 (say (list 'not body))))
             (indented (line "~a = ~a" v (if any? "true" "false"))
                       (line "break"))
             (line "}")))
         (put-named v t to))]
      [(fold-left)
       (let ([acc (car vars)])
         (bind! acc (car lists))
         (over (cdr vars) (cdr lists)
           (lambda () (put body (list 'store (name acc) (var-type acc)))))
         (put-named (name acc) t to))])))

;; Whether e, or a procedure it calls, changes anything or draws a random
;; number, so that the order it is asked in shows.
(define (effects? e)
  (let ([seen '()])
    (let look ([e e])
      (cond
        [(fun? e) (and (not (memq e seen))
                       (begin (set! seen (cons e seen))
                              (look (fun-body e))))]
        [(not (pair? e)) #f]
        [(and (eq? (car e) 'prim)
              (memq (cadr e) '(set-box! random vector-set! string-set!
                               fxvector-set! flvector-set!)))
         #t]
        [(memq (car e) '(set!)) #t]
        [(and (eq? (car e) 'field) (eq? (caadr e) 'set)) #t]
        [(eq? (car e) 'const) #f]
        [else (or (look (car e)) (look (cdr e)))]))))

;; Writes e so that its value is pushed onto v.
(define (put-push e v t)
  (case (car e)
    [(let seq letv)
     (let ([last (car (last-pair e))])
       (put (append (list-head e (- (length e) 1)) (list nothing))
            'ignore)
       (put-push last v t))]
    [else (line "~a.push(~a)" v (as-element (say-as e t) t))]))

(define (put-named v t to)
  (let ([dest (inner* to)])
    (cond [(eq? dest 'return) (line "return ~a" v)]
          [(eq? dest 'ignore) (finish to)]
          [else
           (unless (equal? (cadr dest) v) (line "~a = ~a" (cadr dest) v))
           (finish to)])))

;;; ------------------------------------------------------- writing the module

(define (write-function f)
  (set! writing f)
  (set! lines '())
  (set! depth 1)
  (set! loops '(outside))
  (set! at-work (list (fun-name f)))
  (let* ([own (box-vars f)]
         [params (append (map capture-parameter (capture-parts f))
                         (map (lambda (v)
                                (format "~a: ~a" (plain-name v)
                                        (type-text (var-type v))))
                              (fun-params f)))])
    (unless (null? own)
      (line "~a = ~a { ~a }" (box-name f) (box-type f)
            (join-strings
             (map (lambda (v)
                    (format "~a: ~a" (plain-name v)
                            (if (memq v (fun-params f)) (plain-name v)
                                (zero-text (var-type v)))))
                  own)
             ", ")))
    (when (memq f slot-funs) (line "slot_ = 0.0"))
    (put (fun-body f) 'return)
    ;; a last bare return says nothing
    (when (and (pair? lines) (string=? (car lines) "    return"))
      (set! lines (cdr lines)))
    (when (memq f slot-funs) (line "return slot_"))
    (append
     (if (null? own) '()
         (list (format "struct ~a { ~a }" (box-type f)
                       (join-strings
                        (map (lambda (v)
                               (format "~a: ~a" (plain-name v)
                                       (type-text (var-type v))))
                             own)
                        ", "))
               ""))
     (map (lambda (c) (string-append "// " c)) (fun-comment f))
     (if (quotable?) '("@quotable") '())
     (wrapped
      (format "~a(~a)~a {" (fun-out f) (join-strings params ", ")
              (cond [(memq f slot-funs) " -> float"]
                    [(returns-value?)
                     (string-append " -> " (type-text (fun-ret f)))]
                    [else ""])))
     (reverse lines)
     (list "}" ""))))

;; A long head is broken after a comma.
(define (wrapped s)
  (let loop ([s s] [acc '()])
    (if (<= (string-length s) 80)
        (reverse (cons s acc))
        (let ([at (let back ([i 78])
                    (cond [(< i 20) #f]
                          [(and (char=? (string-ref s i) #\,)
                                (char=? (string-ref s (+ i 1)) #\space))
                           i]
                          [else (back (- i 1))]))])
          (if at
              (loop (string-append "        "
                                   (substring s (+ at 2) (string-length s)))
                    (cons (substring s 0 (+ at 1)) acc))
              (reverse (cons s acc)))))))

(define (write-constant v)
  (set! lines '())
  (set! depth 1)
  (set! names-taken '())
  (set! at-work (list (var-name v)))
  (let ([e (var-init v)] [t (var-type v)]
        [comment (map (lambda (c) (string-append "// " c))
                      (cadr (hashtable-ref globals (var-name v) #f)))])
    (cond
      [(and (simple? e) (memq t '(int long float bool string symbol char)))
       (append comment
               (list (format "const ~a: ~a = ~a" (var-out v) (type-text t)
                             (say-as e t))
                     ""))]
      [else
       ;; a value that is made: a function that makes it
       (let* ([s (say-as e t)] [ls (reverse lines)])
         (append comment
                 (list (format "~a() -> ~a {" (var-out v) (type-text t)))
                 ls
                 (list (format "    return ~a" s) "}" "")))])))

(define (made-constant? v)
  (not (and (simple? (var-init v))
            (memq (var-type v) '(int long float bool string symbol char)))))

(define (write-record r)
  (append
   (map (lambda (c) (string-append "// " c)) (rec-comment r))
   (list (format "struct ~a {" (rec-out r)))
   (map (lambda (f) (format "    ~a: ~a" (snake (fld-name f))
                            (type-text (fld-type f))))
        (rec-fields r))
   (list "}" "")
   (if (not (rec-ref? r))
       '()
       (let ([names (map (lambda (f) (snake (fld-name f))) (rec-fields r))])
         (append
          (wrapped
           (format "new_~a(~a) -> *~a {" (snake (short-name (rec-name r)))
                   (join-strings
                    (map (lambda (n f)
                           (format "~a: ~a" n (type-text (fld-type f))))
                         names (rec-fields r))
                    ", ")
                   (rec-out r)))
          (list (format "    it = heap.new(~a)" (rec-out r)))
          (map (lambda (n) (format "    it.~a = ~a" n n)) names)
          (list "    return it" "}" ""))))))

;; A paint is asked for each pixel; this fills rows of a picture with it.
(define (write-painter f)
  (let* ([ps (map (lambda (v)
                    (cons (plain-name v) (type-text (var-type v))))
                  (cddr (fun-params f)))]
         [names (map car ps)])
    (append
     (list (format "// Fills rows [from, to) of a picture ~a pixels wide with"
                   "across")
           (format "// ~a's paint." (fun-out f)))
     (wrapped
      (format "paint_~a(pix: byte[], pixels: int, from: int, to: int~a) {"
              (fun-out f)
              (apply string-append
                     (map (lambda (p)
                            (format ", ~a: ~a" (car p) (cdr p)))
                          ps))))
     (list "    for (py = from; py < to; py++) {"
           "        for (px = 0; px < pixels; px++) {"
           (format "            put_pixel(pix, 4 * (py * pixels + px), ~a(~a))"
                   (fun-out f) (join-strings (cons* "px" "py" names) ", "))
           "        }" "    }" "}" ""))))

(define (reached-records fs)
  (let ([seen '()])
    (define (look e)
      (cond [(rec? e)
             (unless (memq e seen)
               (set! seen (cons e seen))
               (for-each (lambda (f) (look (fld-type f))) (rec-fields e)))]
            [(var? e) (look (var-type e))]
            [(pair? e) (look (car e)) (look (cdr e))]))
    (for-each (lambda (f)
                (for-each look (fun-params f))
                (for-each look (fun-locals f))
                (look (fun-body f))
                (look (fun-ret f)))
              fs)
    ;; a struct is written after those it holds
    (let ([done '()])
      (define (place r)
        (unless (memq r done)
          (for-each (lambda (f)
                      (let inside ([t (fld-type f)])
                        (cond [(rec? t) (unless (eq? t r) (place t))]
                              [(pair? t) (inside (car t))
                                         (inside (cdr t))])))
                    (rec-fields r))
          (unless (memq r done) (set! done (cons r done)))))
      (for-each place (reverse seen))
      (reverse done))))

(define (reset!)
  (for-each hashtable-clear! (list globals records accessors functions tests
                                   constants box-names rests))
  (set! order '())
  (set! pair-structs '())
  (set! names-taken '()))

;; Returns the module of the port described by description, as one string.
(define (translate description)
  (reset!)
  (set! port-info (cdr description))
  (let ([forms (map (lambda (d) (cons (car d) (reworded (cdr d))))
                    (apply append (map read-library (info 'from))))])
    (for-each (lambda (d) (take-definition! (car d) (cdr d))) forms)
    (for-each (lambda (d) (take-definition! '() d)) (info 'also))
    (for-each (lambda (c) (take-colors! (car c) (cdr c) (map cdr forms)))
              (info 'own-colors)))
  ;; a record or a value given types by hand
  (for-each
   (lambda (h)
     (let ([r (hashtable-ref records (car h) #f)])
       (for-each (lambda (f t) (when t (fld-type-set! f (named-type t))))
                 (rec-fields r) (cdr h))))
   (info 'fields))
  (let ([roots (map (lambda (r)
                      (let ([f (or (function-of (car r))
                                   (fail "no procedure ~s" (car r)))])
                        ;; (a paint's own list says its types)
                        (unless (null? (cdr r))
                          (for-each (lambda (v t)
                                      (var-type-set! v (named-type t)))
                                    (fun-params f) (cdr r)))
                        f))
                    (info 'roots))])
    ;; the values asked for by name, besides those the procedures reach
    (for-each (lambda (v) (or (constant-of v) (fail "no value ~s" v)))
              (info 'values))
    (let ([fs (all-functions)])
      (close-captures! fs)
      (for-each (lambda (f) (find-tests! (fun-body f))) fs)
      (for-each
       (lambda (h)   ; (procedure variable type)
         (for-each (lambda (f)
                     (when (eq? (fun-name f) (car h))
                       (for-each (lambda (v)
                                   (when (eq? (var-name v) (cadr h))
                                     (var-type-set! v (named-type
                                                       (caddr h)))))
                                 (fun-locals f))))
                   fs))
       (info 'types))
      (let again ([n 0])
        (set! changed? #f)
        (vector-for-each (lambda (v) (grow-var! v (infer (var-init v))))
                         (hashtable-values constants))
        (for-each
         (lambda (f)
           (set! at-work (list (fun-name f)))
           (let ([t (infer (fun-body f))])
             (grow! (fun-ret f)
                    (if (leaves? (fun-body f)) (join 'nil t) t)
                    (lambda (t) (fun-ret-set! f t))))
           (demand! (fun-body f) (fun-ret f)))
         fs)
        (when (> n 60) (fail "the types never settle"))
        (when changed? (again (+ n 1))))
      ;; what was only ever #f is a boolean
      (for-each (lambda (f)
                  (for-each (lambda (v)
                              (when (eq? (var-type v) 'nil)
                                (var-type-set! v 'bool)))
                            (append (fun-params f) (fun-locals f))))
                fs)
      ;; names: the functions first, then what is inside them
      (for-each (lambda (f)
                  (unless (fun-parent f)
                    (fun-out-set! f (global-out (fun-name f)))))
                fs)
      (for-each (lambda (f)
                  (when (fun-parent f)
                    (let ([n (format "~a_~a" (global-out (fun-name (top f)))
                                     (snake (fun-name f)))])
                      (let loop ([i 1])
                        (let ([m (if (= i 1) n (format "~a~a" n i))])
                          (if (exists (lambda (g) (equal? (fun-out g) m)) fs)
                              (loop (+ i 1))
                              (fun-out-set! f m)))))))
                fs)
      (let ([outs (map fun-out fs)])
        ;; one named as what it calls elsewhere would call itself
        (for-each
         (lambda (e)
           (let ([there (if (and (> (length e) 4) (string? (list-ref e 4)))
                            (list-ref e 4)
                            (snake (car e)))])
             (when (and (member there outs)
                        (not (hashtable-ref functions (car e) #f)))
               (fail "a procedure would be ~a, which is ~s's (use as)" there
                     (car e)))))
         (info 'extern))
        (let twice ([os outs])
          (unless (null? os)
            (when (member (car os) (cdr os))
              (fail "two procedures would be ~a" (car os)))
            (twice (cdr os))))
        (let* ([known (append (map var-out
                                   (vector->list (hashtable-values constants)))
                              (map (lambda (e) (if (> (length e) 4)
                                                   (let ([n (list-ref e 4)])
                                                     (if (string? n) n ""))
                                                   (snake (car e))))
                                   (info 'extern))
                              (if (memq 'sch_draw (info 'imports))
                                  '("font")
                                  '())
                              outs)]
               [bodies
                (map (lambda (f)
                       (unless (fun-parent f)
                         (set! names-taken known))
                       (cons f #f))
                     fs)]
               [families
                (map (lambda (f) (cons f (filter (lambda (g)
                                                   (eq? (top g) f))
                                                 fs)))
                     (filter (lambda (f) (not (fun-parent f))) fs))]
               [text
                (apply append
                       (map (lambda (family)
                              (set! names-taken known)
                              ;; the outer one names what the inner share
                              (let* ([f (car family)]
                                     [first (write-function f)]
                                     [rest (map write-function
                                                (remq f (cdr family)))])
                                (append (apply append (reverse rest)) first
                                        (if (eq? 'paint
                                                 (car (hashtable-ref
                                                       globals (fun-name f)
                                                       #f)))
                                            (write-painter f) '()))))
                            families))]
               [consts
                (apply append
                       (map write-constant
                            (sort (lambda (a b)
                                    (string<? (var-out a) (var-out b)))
                                  (vector->list
                                   (hashtable-values constants)))))]
               [recs (apply append (map write-record (reached-records fs)))]
               [pairs
                (apply append
                       (map (lambda (p)
                              (list (struct-text (car p) (cdr p)) ""))
                            pair-structs))]
               [all (append (header description) recs pairs consts text)])
          (made-constants-called
           (join-strings all "\n")))))))

(define (struct-text name t)
  (format "struct ~a { ~a }" name
          (join-strings
           (map (lambda (t* n)
                  (format "~a: ~a"
                          (if (eq? (car t) 'pair)
                              (list-ref '("head" "tail") n)
                              (row-field t n))
                          (type-text t*)))
                (cdr t) (iota (length (cdr t))))
           ", ")))

;; A value that is made is asked for by calling its function. The names
;; are the module's own, so a use is the name with no call after it.
(define (made-constants-called text)
  (let ([made (filter made-constant?
                      (vector->list (hashtable-values constants)))])
    (fold-left
     (lambda (text v) (add-calls text (var-out v)))
     text made)))
(define (add-calls text n)
  (let ([out (open-output-string)] [k (string-length n)]
        [len (string-length text)])
    (define (word? i)
      (and (>= i 0) (< i len)
           (let ([c (string-ref text i)])
             (or (char-alphabetic? c) (char-numeric? c) (char=? c #\_)))))
    (let loop ([i 0])
      (cond
        [(>= i len) (get-output-string out)]
        [(and (<= (+ i k) len) (string=? (substring text i (+ i k)) n)
              (not (word? (- i 1))) (not (word? (+ i k)))
              (not (and (< (+ i k) len)
                        (memv (string-ref text (+ i k)) '(#\())))
              (not (and (> i 0) (memv (string-ref text (- i 1))
                                      '(#\" #\.))))
              (not (in-comment? text i)))
         (put-string out n) (put-string out "()") (loop (+ i k))]
        [else (write-char (string-ref text i) out) (loop (+ i 1))]))))
(define (in-comment? text i)
  (let back ([j i])
    (cond [(or (< j 1) (char=? (string-ref text j) #\newline)) #f]
          [(and (char=? (string-ref text j) #\/)
                (char=? (string-ref text (- j 1)) #\/)) #t]
          [else (back (- j 1))])))

(define (top f) (if (fun-parent f) (top (fun-parent f)) f))

(define (leaves? e)
  (and (pair? e) (or (eq? (car e) 'leave)
                     (exists (lambda (x) (and (pair? x) (leaves? x)))
                             (if (list? e) e (list (car e) (cdr e)))))))

;; A type as ports.ss writes it: a record by its name.
(define (named-type t)
  (cond [(and (symbol? t) (hashtable-ref records t #f)) => rec-type]
        [(symbol? t) t]
        [else (cons (car t) (map named-type (cdr t)))]))

(define (header d)
  (append
   (list "// Generated by tools/aether.ss: do not edit. Change the translator,"
         "// or what it takes (tools/aether/ports.ss), and run"
         "//   scheme --script tools/aether.ss --all"
         (format "// From ~a." (join-strings (info 'from) ", "))
         "//")
   (map (lambda (c) (if (string=? c "") "//" (string-append "// " c)))
        (info 'says))
   (list "" "import std.math" "import std.string" "import std.heap")
   ;; a module's name, or a string that says what is taken of one
   (map (lambda (m) (if (string? m) (format "import ~a" m)
                        (format "import ~a (*)" m)))
        (info 'imports))
   (list "")))

;;; ------------------------------------------------------------ the command

;; An app's own is beside it; the rest is in lib.
(define (module-path name)
  (let ([app (assq name homes)])
    (if app
        (format "~a/~a.ae" (cdr app) name)
        (format "lib/~a/module.ae" name))))
(define homes '())
(define (homes! . xs) (set! homes xs))

(define (write-port description check?)
  (let* ([text (if (procedure? (cdr description))
                   ((cdr description))
                   (translate description))]
         [text (string-append text (if (string-suffix? "\n" text) "" "\n"))]
         [path (at-root (module-path (car description)))])
    (cond
      [check?
       (let ([now (if (file-exists? path)
                      (call-with-input-file path get-string-all)
                      "")])
         (unless (equal? now text)
           (format (current-error-port)
                   "aether.ss: ~a is not what it would write now\n"
                   (module-path (car description)))
           (set! stale? #t)))]
      [else
       (unless (file-exists? (path-parent path))
         (mkdir (path-parent path)))
       (call-with-output-file path (lambda (p) (put-string p text)) 'replace)
       (printf "~a\n" (module-path (car description)))])))
(define stale? #f)

(define (string-suffix? s text)
  (let ([k (string-length s)] [n (string-length text)])
    (and (>= n k) (string=? s (substring text (- n k) n)))))

(define ports '())
(define (port! name . description)
  (set! ports (append ports (list (cons name description)))))
(define (data-port! name make)
  (set! ports (append ports (list (cons name make)))))
(define (drawing! . xs) (set! drawing xs))

(load (at-root "tools/aether/ports.ss"))

(let ([args (cdr (command-line))])
  (cond
    [(null? args) (fail "name a port, --all or --check")]
    [(member "--check" args)
     (for-each (lambda (p) (write-port p #t)) ports)
     (when stale? (exit 1))]
    [(member "--all" args) (for-each (lambda (p) (write-port p #f)) ports)]
    [else
     (for-each
      (lambda (a)
        (let ([p (assq (string->symbol a) ports)])
          (unless p (fail "no port ~a" a))
          (write-port p #f)))
      args)]))
