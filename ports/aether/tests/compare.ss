;;; ports/aether/tests/compare.ss — holds what a port did to what Schevana's
;;; own library did.
;;;
;;;   scheme --script ports/aether/tests/compare.ss <name> <oracle> <port>
;;;
;;; The two lists must have the same lines, word for word, but for their
;;; numbers: a number with a point may differ by 0.02, and a level of a
;;; pixel or a color, one of the whole numbers after px or between commas,
;;; by 1. It says the first line that differs, and how many do.

(import (chezscheme))

(define (lines-of path)
  (call-with-input-file path
    (lambda (p)
      (let loop ([acc '()])
        (let ([l (get-line p)])
          (if (eof-object? l) (reverse acc) (loop (cons l acc))))))))

;; Splits s at spaces and commas.
(define (words s)
  (let loop ([cs (string->list s)] [word '()] [acc '()])
    (define (done) (if (null? word) acc
                       (cons (list->string (reverse word)) acc)))
    (cond [(null? cs) (reverse (done))]
          [(memv (car cs) '(#\space #\,)) (loop (cdr cs) '() (done))]
          [else (loop (cdr cs) (cons (car cs) word) acc)])))

(define (has-point? s) (memv #\. (string->list s)))
(define (near? a b level?)
  (or (string=? a b)
      (let ([x (string->number a)] [y (string->number b)])
        (and x y
             (cond [(or (has-point? a) (has-point? b)) (<= (abs (- x y)) 0.02)]
                   [level? (<= (abs (- x y)) 1)]
                   [else #f])))))

(define (same? a b)
  (or (string=? a b)
      (let ([level? (or (memv #\, (string->list a))
                        (and (> (string-length a) 2)
                             (string=? (substring a 0 2) "px")))]
            [x (words a)] [y (words b)])
        (and (= (length x) (length y))
             (for-all (lambda (p q) (near? p q level?)) x y)))))

(let* ([args (cdr (command-line))] [name (car args)]
       [ours (lines-of (cadr args))] [theirs (lines-of (caddr args))])
  (let loop ([a ours] [b theirs] [n 1] [bad 0])
    (cond
      [(and (null? a) (null? b))
       (when (or (> bad 0) (= n 1))
         (printf "~a: ~a of ~a lines differ\n" name bad (- n 1))
         (exit 1))
       (printf "~a: ~a lines the same\n" name (- n 1))]
      [(or (null? a) (null? b))
       (printf "~a: Schevana has ~a lines, the port ~a (~a differ before)\n"
               name (length ours) (length theirs) bad)
       (exit 1)]
      [(same? (car a) (car b)) (loop (cdr a) (cdr b) (+ n 1) bad)]
      [else
       (when (< bad 3)
         (printf "~a, line ~a:\n  Schevana ~a\n  the port ~a\n" name n (car a)
                 (car b)))
       (loop (cdr a) (cdr b) (+ n 1) (+ bad 1))])))
