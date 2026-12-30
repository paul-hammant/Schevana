;;; tests/oracle.ss — what Schevana's own libraries compute and
;;; draw, for the ports to be held to.
;;;
;;;   scheme --script <here>/tests/oracle.ss <name>   from Schevana's root
;;;
;;; It reads a library's forms as tools/aether.ss does and evaluates them in
;;; Chez beside the real core, then runs a scenario and prints a line for
;;; each thing it did. Only what would need a screen stands in: a drawing
;;; procedure prints what it is asked to draw, and text is measured by its
;;; length. Random numbers come from the port's own generator, so that both
;;; draw the same ones. tests/trace.ae runs the same scenarios
;;; on the ports, and compare.ss holds one list to the other.

(import (chezscheme))
(library-directories '((".". ".cache/oracle")))

(eval '(import (schevana core)))

;; The palettes and a style register themselves as they are run.
(define palette-names
  '(tokyo-night adwaita-dark adwaita catppuccin crayons forest genera gruvbox
    interlisp neon nord open-look p4 paper phosphor sakura sunset terracotta))
(invoke-library '(schevana styles spine))
(for-each (lambda (p) (invoke-library (list 'schevana 'palettes p)))
          palette-names)

(define (library-forms path)
  (cddddr (call-with-input-file path
            (lambda (p)
              (let loop ()
                (let ([x (read p)])
                  (if (and (pair? x) (eq? (car x) 'library)) x (loop))))))))

;; Evaluates the definitions of the library at path here; what registers an
;; app or a setting is left.
(define (take-library! path)
  (for-each
   (lambda (x)
     (when (and (pair? x)
                (memq (car x) '(define define-worklet define-part
                                define-record-type
                                define-paint define-compute-shader
                                define-shader-helpers
                                define-shader-constant)))
       (eval x)))
   (library-forms path)))

;;; ---------------------------------------------------- the shader language

(eval
 '(begin
    (define-syntax define-worklet
      (syntax-rules () [(_ head body ...) (define head body ...)]))
    (define-syntax define-part
      (syntax-rules () [(_ head body ...) (define head body ...)]))
    (define-syntax define-shader-constant
      (syntax-rules () [(_ name v) (define name v)]))
    (define-syntax define-shader-helpers
      (syntax-rules () [(_ name d ...) (begin d ...)]))
    (define-syntax use-shader-helpers
      (syntax-rules () [(_ name) (define unused 0)]))
    (define-syntax define-paint
      (syntax-rules ()
        [(_ (name x y) ([p t] ...) body ...)
         (define (name x y p ...) body ...)]))
    (define-syntax define-compute-shader
      (syntax-rules ()
        [(_ (name i j) ([p t . how] ...) body ...)
         (define (name i j p ...) body ...)]))
    (define-syntax do-bounded
      (syntax-rules ()
        [(_ n (spec ...) (test res ...) body ...)
         (do ([rounds 0 (fx1+ rounds)] spec ...)
             ((or (fx= rounds n) test) res ...)
           body ...)]))
    (define (clamp01 v) (flmax 0.0 (flmin 1.0 v)))
    (define (fx-ref v i) (fxvector-ref v i))
    (define (fx-set! v i x) (fxvector-set! v i x))
    (define (fl-ref v i) (flvector-ref v i))
    (define (fl-set! v i x) (flvector-set! v i x))))

;; A shader's whole numbers are words of 32 bits, which wrap.
(define (words-of-32!)
  (eval
   '(begin
      (define (wrap n)
        (let ([m (logand n #xffffffff)])
          (if (>= m #x80000000) (- m #x100000000) m)))
      (define (fx* . xs) (wrap (apply * xs)))
      (define (fx+ . xs) (wrap (apply + xs)))
      (define (fxsrl a n) (ash (logand a #xffffffff) (- n)))
      (define (fxsll a n) (wrap (ash a n)))
      (define (fxxor a b) (logxor a b))
      (define (fxand a b) (logand a b))
      (define (fxior . xs) (apply logor xs)))))

;;; -------------------------------------------------------- random numbers

(define random-state 20261223)
(define (seed! s) (set! random-state s))
(define (step!)
  (set! random-state (mod (* random-state 48271) 2147483647))
  random-state)
(define (random x)
  (if (flonum? x)
      (/ (* x (inexact (- (step!) 1))) 2147483646.0)
      (mod (step!) x)))

;;; --------------------------------------------------------------- drawing

(define (n2 v)
  (let* ([v (inexact v)] [s (exact (floor (+ 0.5 (* 100 (abs v)))))])
    (format "~a~a.~a~a" (if (and (< v 0) (> s 0)) "-" "") (quotient s 100)
            (quotient (mod s 100) 10) (mod s 10))))

(define (stroke-round v) (exact (round (* 255 (max 0.0 (min 1.0 v))))))

(define shifts '((0.0 0.0 1.0)))   ; where drawing is: (x y scale), inner first
(define (sx x) (+ (car (car shifts)) (* (caddr (car shifts)) x)))
(define (sy y) (+ (cadr (car shifts)) (* (caddr (car shifts)) y)))
(define (sk k) (* (caddr (car shifts)) k))

(define (ink-text c)
  (cond
    [(and (pair? c) (memq (car c) '(linear-gradient radial-gradient)))
     (let* ([linear? (eq? (car c) 'linear-gradient)] [n (if linear? 4 3)]
            [at (list-head (cdr c) n)] [colors (list-tail (cdr c) n)])
       (format "~a~a~a" (if linear? "linear" "radial")
               (apply string-append
                      (map (lambda (v f) (format " ~a" (n2 (f v)))) at
                           (if linear? (list sx sy sx sy) (list sx sy sk))))
               (apply string-append
                      (map (lambda (c) (format " ~a" (ink-text c)))
                           colors))))]
    [else
     (let-values ([(r g b a)
                                                    (core-color-rgba c)])
       (format "~a,~a,~a,~a" (stroke-round r) (stroke-round g)
               (stroke-round b) (stroke-round a)))]))
(define (shape what numbers c)
  (printf "~a~a ~a\n" what
          (apply string-append
                 (map (lambda (v) (format " ~a" (n2 v))) numbers))
          (ink-text c)))

(define core-color-rgba (eval 'color-rgba))
(define (size-of f)   ; a font's size: a role of the theme's, or its own
  (cond [(symbol? f)
         (case f
           [(ui-small) 11] [(big) 26] [(mono) 14] [(heading) 18] [else 13])]
        [else (cadr f)]))

(define (flat ps)
  (apply append (map (lambda (p) (list (sx (car p)) (sy (cdr p)))) ps)))

(define fill-box
  (case-lambda
    [(x y w h c) (fill-box x y w h c 0)]
    [(x y w h c r) (shape "box" (list (sx x) (sy y) (sk w) (sk h) (sk r)) c)]))
(define stroke-box
  (case-lambda
    [(x y w h c) (stroke-box x y w h c 1 0)]
    [(x y w h c k) (stroke-box x y w h c k 0)]
    [(x y w h c k r)
     (shape "border" (list (sx x) (sy y) (sk w) (sk h) (sk k) (sk r)) c)]))
(define (fill-circle x y r c) (shape "disc" (list (sx x) (sy y) (sk r)) c))
(define stroke-circle
  (case-lambda
    [(x y r c) (stroke-circle x y r c 1)]
    [(x y r c k) (shape "ring" (list (sx x) (sy y) (sk r) (sk k)) c)]))
(define draw-line
  (case-lambda
    [(a b c d ink) (draw-line a b c d ink 1)]
    [(a b c d ink k)
     (shape "line" (list (sx a) (sy b) (sx c) (sy d) (sk k)) ink)]))
(define draw-polyline
  (case-lambda
    [(ps c) (draw-polyline ps c 1)]
    [(ps c k) (shape "polyline" (append (flat ps) (list (sk k))) c)]))
(define (fill-polygon ps c) (shape "polygon" (flat ps) c))
(define (text-width s f) (* 0.6 (size-of f) (string-length s)))
(define (draw-text x y s c f)
  (shape (format "text ~a |" s) (list (sx x) (sy y) (sk (size-of f))) c)
  (+ x (text-width s f)))
(define (font family size . more) (list family size))
(define (font-line-height f) (* 1.2 (size-of f)))
(define (text-draw-centered x y w h s c f)
  (draw-text (+ x (/ (- w (text-width s f)) 2))
             (+ y (/ (- h (font-line-height f)) 2)) s c f))
(define (fill-glow x y r c)
  (fill-circle x y r ((eval 'radial-gradient) x y r c
                      ((eval 'alpha) c 0))))

;;; ------------------------------------------------------ windows' frames

;; A window as a frame sees it, and what the core would say of it.
(define-record-type fw
  (fields app title w h max? covered? pop-up? icon?))

(define (frame-world!)
  (frame-libraries!)
  (frame-words!)
  (frame-kit!))

(define (frame-libraries!)
  (for-each invoke-library
            '((schevana kits app) (schevana kits color) (schevana kits ui)))
  ;; the core's own, before what stands in for them has their names
  (for-each eval
            '((import (only (schevana kits app) app-color)
                      (only (schevana kits color) color-readable-on
                            color->fixnum))
              (define core-theme theme)
              (define core-font-size font-size)
              (define core-get-font get-font)
              (define (role-size f) (core-font-size (core-get-font f))))))

;; What stands in for the core and the kit.
(define (frame-words!)
  (eval
   '(begin
      (define-syntax with-clip
        (syntax-rules () [(_ box body ...) (let () body ...)]))
      (define-syntax with-turn
        (syntax-rules () [(_ angle body ...) (let () body ...)]))
      (define-syntax with-translation
        (syntax-rules ()
          [(_ (dx dy) body ...)
           (shifted (list (sx dx) (sy dy) (sk 1)) (lambda () body ...))]))
      (define-syntax with-scale
        (syntax-rules ()
          [(_ (k) body ...)
           (shifted (list (sx 0) (sy 0) (sk k)) (lambda () body ...))]))
      (define-syntax define-made
        (syntax-rules () [(_ name v) (define name v)]))
      (define (shifted s draw)
        (set! shifts (cons s shifts))
        (draw)
        (set! shifts (cdr shifts)))
      (define (draw-scale) (inexact (sk 1)))
      (define window-w fw-w)
      (define window-h fw-h)
      (define window-title fw-title)
      (define window-app fw-app)
      (define (window-bg win) 'window-bg)
      (define maximized? fw-max?)
      (define (shaded? win) #f)
      (define window-covered? fw-covered?)
      (define (window-ref win key . default)
        (and (eq? key 'above) (fw-pop-up? win)))
      (define (ui-title-icon win)
        (and (fw-icon? win)
             (lambda (x y s flags) (shape "icon" (list x y s) 'text))))
      (define (window-shadow win x y w h r focused?)
        (let ([size (theme 'shadow)])
          (unless (maximized? win)
            (shape "shadow" (list x y w h r (if focused? size
                                                (quotient size 2)))
                   0))))
      (define (get-font f) f)
      (define (font-family f) "")
      (define (font-size f) (size-of f))
      (define (font-ascent f) (* 0.95 (size-of f)))
      (define (font-char-width f) (* 0.6 (size-of f)))
      (define (text-face-extent f)
        (values (* 0.95 (size-of f)) (* 0.25 (size-of f))))
      (define (text-ink s f)
        (values 0.0 (* -0.7 (size-of f)) (text-width s f)
                (* 0.7 (size-of f))))
      (define (title-height)
        (exact (max (theme 'title-height)
                    (round (+ 7 (font-line-height 'title))))))
      (define (ui-control-height)
        (exact
         (cond
             [(theme 'adwaita?)
              (+ 10 (max 24 (round (font-line-height 'ui))))]
             [(memq (core-theme 'window-style) '(genera cadr))
              (round (+ (font-line-height 'ui) 6))]
             [else
             (max 28 (round (+ (font-line-height 'ui) 13)))])))
      (define (ui-glyph-size)
        (if (theme 'adwaita?) 16 (round (* 4/5 (font-line-height 'ui)))))
      (define (ui-frame-scrollbar win) (void))
      (define (fill-gradient x y w h top bottom)
        (fill-box x y w h (linear-gradient x y x (+ y h) top bottom)))
      (define (theme key)
        (case key
          [(adwaita?) (memq (core-theme 'window-style) '(adwaita gnome))]
          ;; (by the fonts' stand-in sizes, as all else here)
          [(genera-choice-side)
           (exact (round (if (eq? (core-theme 'window-style) 'cadr)
                             (font-line-height 'mono)
                             (font-ascent 'ui))))]
          [(menu-item-height menu-separator-height menu-pad menu-text-x)
           (menu-size key (core-theme 'window-style))]
          [else (core-theme key)])))))

;; A menu's sizes that a style makes from its fonts, by the stand-in sizes.
(define (menu-size key style)
  (let* ([line (lambda (f) (exact (round (font-line-height f))))]
         [cell (* 2 (quotient (+ (line 'title) 6) 2))]
         [arrow (* 2 (round (* 7/20 cell)))]
         [row (line ((eval 'core-theme) 'menu-font))])
    (define (item)
      (case style
        [(genera) (+ row 4)] [(cadr) (+ row 2)] [(interlisp) row]
        [(cons) (+ cell arrow)]
        [else (max 26 (exact (round (+ 11 (font-line-height 'ui)))))]))
    (cond
      [(eq? key 'menu-item-height) (item)]
      [(and (memq style '(genera cadr)) (eq? key 'menu-separator-height))
       (item)]
      [(and (eq? style 'cons) (eq? key 'menu-separator-height)) arrow]
      [(eq? style 'cons) (* 2 (round (* 3/20 cell)))]
      [else ((eval 'core-theme) key)])))

(define (frame-kit!)
  ;; the roles' sizes are the style's
  (set! size-of
    (lambda (f)
      (cond [(pair? f) (cadr f)]
            [(symbol? f) ((eval 'role-size) f)]
            [else ((eval 'core-font-size) f)])))
  (for-each (lambda (x)
              (when (and (pair? x) (memq (car x) '(define-part define))
                         (pair? (cadr x))
                         (memq (caadr x) '(ui-draw-glyph ui-frame-glyph
                                           ui-fade)))
                (eval (cons 'define (cdr x)))))
            (library-forms "schevana/kits/ui.sls"))
  (for-each (lambda (x)
              (when (and (pair? x) (eq? (car x) 'define) (pair? (cadr x))
                         (memq (caadr x) '(text-within text-fit)))
                (eval x)))
            (library-forms "schevana/kits/text.sls")))

(define frame-files
  '((adwaita "adwaita/colors" "adwaita/text" "adwaita/window")
    (cadr "genera") (cons "cons/cells") (gnome "adwaita/colors" "adwaita/text"
                                               "adwaita/window")
    (open-look "open-look/fonts" "open-look")))

(define long-title "A window with quite a long title, as a browser's may be")
(define frame-cases   ; app title w h max covered pop-up icon focus hover press
  `((clock "Clock" 400 300 #f #f #f #f #t #f #f)
    (clock "Clock" 400 300 #f #f #f #f #f #f #f)
    (clock "Clock" 401 299 #f #f #f #t #t #f #f)
    (life "Life" 400 300 #f #t #f #t #f close #f)
    (life "Life" 400 300 #f #f #f #f #t close close)
    (life "Life" 400 300 #f #f #f #f #t minimize #f)
    (rings "Rings" 500 300 #f #f #f #f #t maximize maximize)
    (rings "Rings" 500 300 #f #f #f #f #t title move)
    (rings "Rings" 1200 734 #t #f #f #f #t maximize #f)
    (rings "Rings" 1200 734 #t #f #f #t #f #f #f)
    (tasks ,long-title 420 200 #f #f #f #f #t #f #f)
    (tasks ,long-title 230 160 #f #f #t #t #f close #f)
    (tasks "Tasks: a board" 150 90 #f #f #t #f #t #f close)
    (repl "" 300 200 #f #f #f #f #t #f #f)
    (repl "a: b" 90 60 #f #f #f #f #f #f #f)))

;; A window as a bar sees it.
(define-record-type bw (fields id title away?))

(define (bar-world!)
  (eval
   '(begin
      (define *focus* #f)
      (define *hover* #f)
      (define *windows* '())
      (define window? bw?)
      (define window-id bw-id)
      (define window-title bw-title)
      (define (visible? w) (not (bw-away? w)))
      (define (window-ref w key . default) #f)
      (define (screen-w) 1200)
      (define (screen-h) 800)
      (define (ui-draw-window-icon w x y s flags)
        (shape "icon" (list x y s) (if (memq 'dim flags) 'text-faint 'text)))
      (define (string-join ss between)
        (if (null? ss) ""
            (fold-left (lambda (a b) (string-append a between b))
                       (car ss) (cdr ss))))
      (define (text-widest ss f)
        (apply max 0 (map (lambda (s) (text-width s f)) ss)))))
  (for-each (lambda (x)
              (when (and (pair? x) (eq? (car x) 'define) (pair? (cadr x))
                         (memq (caadr x) '(string-join filter-map)))
                (eval x)))
            (library-forms "schevana/base.sls"))
  ;; words of one length fill a line as they do in the port
  (eval '(define (ui-wrap-lines s w f most)
           (let loop ([ws (words-of s)] [line #f] [lines '()])
             (cond
               [(null? ws)
                (values (reverse (if line (cons line lines) lines)) #f)]
               [else
                (let ([longer (if line (string-append line " " (car ws))
                                  (car ws))])
                  (cond
                    [(or (not line) (<= (text-width longer f) w))
                     (loop (cdr ws) longer lines)]
                    [(= (length lines) (- most 1))
                     (values (reverse (cons (text-fit longer w f) lines)) #t)]
                    [else (loop (cdr ws) (car ws) (cons line lines))]))])))))

(define (words-of s)
  (let loop ([cs (string->list s)] [word '()] [words '()])
    (define (done) (cons (list->string (reverse word)) words))
    (cond [(null? cs) (reverse (done))]
          [(char=? (car cs) #\space) (loop (cdr cs) '() (done))]
          [else (loop (cdr cs) (cons (car cs) word) words)])))

(define three
  (list (make-bw 1 "Clock" #f) (make-bw 2 "REPL" #t)
        (make-bw 3 "Tasks: a board of them" #f)))
(define nine
  (map (lambda (i) (make-bw i (format "~a and its long title" i) (= i 4)))
       (iota 9)))
(define bar-cases   ; windows focus hover open? doc
  `((,three 0 #f #f #f)
    (,three 2 (surface taskbar 1) #f "Mouse-L: Move.")
    (,three #f (surface topbar launcher) #t #f)
    (,nine 5 (surface taskbar launcher) #t
           ,(apply string-append (map (lambda (i) "Mouse-L: Move; ")
                                      (iota 30))))
    (() #f #f #f #f)))

(define (say-bars name parts)
  ((eval 'set-style!) name)
  (let ([status '((busy . "busiest 1.5 ms") (memory . "heap 100.1 MB")
                  (procs . #f) (clock . "Thu 24 Dec   10:20:30"))]
        [hint "F1 apps  ·  Ctrl+Tab switch  ·  right-click desktop"])
    (for-each
     (lambda (c n)
       (apply
        (lambda (windows focus hover open? doc)
          (say "bars" name n)
          (eval `(begin
                   (set! *windows* ',(reverse windows))
                   (set! *focus* ',(and focus (list-ref windows focus)))
                   (set! *hover*
                     ',(if (and hover (number? (caddr hover)))
                           (list 'surface 'taskbar
                                 (list-ref windows (caddr hover)))
                           hover))))
          (for-each
           (lambda (part h)
             (let* ([areas (if (car part)
                               (apply (eval (car part)) h
                                      (if (eq? h 28) '() (list hint)))
                               '())])
               (for-each (lambda (a)
                           (say (if (bw? (car a)) (bw-id (car a)) (car a))
                                (inexact (cadr a)) (inexact (caddr a))
                                (inexact (cadddr a))
                                (inexact (list-ref a 4))))
                         areas)
               (when (cadr part)
                 (apply (eval (cadr part)) h areas
                        (and open? (if (eq? name 'gnome) 'grid 'menu)) doc
                        status (if (eq? h 28) '() (list hint))))))
           parts '(28 64)))
        c))
     bar-cases (iota (length bar-cases)))))

;; The controls: each part, by the names a style gives it, over its states.
(define control-states
  '(() (hover) (pressed hover) (focused) (disabled) (disabled hover)
    (primary) (primary hover) (primary pressed) (selected) (selected hover)
    (danger) (danger hover) (quiet) (quiet hover) (checked) (checked hover)
    (checked focused) (checked disabled) (selected first) (last)
    (join-left) (join-right pressed)))

(define (say-controls name parts)
  ((eval 'set-style!) name)
  (say "controls" name)
  (for-each
   (lambda (p)
     (let ([draw (eval (cadr p))] [size (caddr p)])
       (when size
         (for-each
          (lambda (l)
            (let-values ([(w h) (apply (eval size)
                                  (case (car p)
                                    [(button) (list l #f)]
                                    [(tab) (list (list l "Second"))]
                                    [else (list l)]))])
              (say "size" (inexact w) (inexact h))))
          '("OK" "Randomize (R)")))
       (for-each
        (lambda (flags)
          (case (car p)
            [(button) (draw 20 30 130 34 flags "Randomize" #f)
                      (draw 20 30 60 28 flags "A longer label" #f)]
            [(slider) (draw 20 30 200 24 flags 0.35 #f)
                      (draw 20 30 100 24 flags 0.0 #f)]
            [(mark) (draw 20 30 150 28 flags "Gravity")
                    (draw 20 30 60 30 flags #f)]
            [else (draw 20 30 90 34 flags "Board")]))
        control-states)))
   parts))

;; The menus: the launcher's, a window's, one being typed in, and one with an
;; entry that can't be chosen.
(define (menu-cases)
  (define (icon x y s flags) (shape "icon" (list x y s) 'text))
  (define (app name) (list name void icon))
  (define (deed name) (cons name void))
  (define apps (map app '("Clock" "REPL" "Prism Relay" "Tasks")))
  (define window
    (list (deed "Maximize\tCtrl+Shift+M") (deed "Minimize\tCtrl+Shift+N")
          'separator (deed "Close\tCtrl+Shift+W")))
  (let ([make (eval 'make-menu)])
    ;; menu chosen flags
    (list (list (make 6 4 apps 0 "" #t 'launcher) 0 '())
          (list (make 6 4 apps 0 "clo" #t 'launcher) 0 '())
          (list (make 1100 700 window 1 "" #f 'launcher) 1 '())
          (list (make 300 200 window 3 "" #f 'launcher) 3 '(pressed))
          (list (make 300 200 (list (deed "One") (cons "Not now" #f)
                                    (deed "Three and more words"))
                      0 "" #f 'launcher)
                #f '())
          ;; a widget's own, its choice marked
          (list (make 400 90 (list (deed "Any") (deed "bug  ✓") (deed "chore"))
                      1 "" #f 'choices)
                1 '()))))

;; GNOME's app grid: how many entries, the page, what is typed, whether the
;; field shows that it has the keys, the chosen entry, and what is hovered.
(define grid-cases
  '((17 0 "" #f #f #f) (17 0 "cl" #t 0 1) (60 1 "" #f 25 (page . 0))
    (60 0 "" #t #f search) (3 0 "clo" #t 2 #f) (0 0 "zzz" #t #f #f)))
(define (say-grid)
  (define (name what)
    (cond [(fixnum? what) (format "tile ~a" what)]
          [(pair? what) (format "page ~a" (cdr what))]
          [else what]))
  (for-each
   (lambda (c i)
     (apply
      (lambda (n page typed focus? sel hover)
        (say "grid" i)
        (let ([areas ((eval 'gnome-app-grid-areas) n page)]
              [entries (map (lambda (k)
                              (cons* (format "Entry ~a" k)
                                     (and (odd? k) 'clock) void))
                            (iota n))])
          (for-each (lambda (a)
                      (apply say (name (car a)) (map inexact (cdr a))))
                    areas)
          (eval `(set! *hover* ',(and hover (list 'surface 'app-grid hover))))
          ((eval 'gnome-draw-app-grid) entries areas typed focus? page sel)
          (eval '(set! *hover* #f))))
      c))
   grid-cases (iota (length grid-cases))))

(define (say-menus name areas draw)
  ((eval 'set-style!) name)
  (for-each
   (lambda (c n)
     (let* ([m (car c)] [as (areas m)])
       (say "menus" name n)
       (for-each (lambda (a) (apply say (car a) (map inexact (cdr a)))) as)
       (draw m as (cadr c)
             (append (if (eq? ((eval 'core-theme) 'menu-hover) 'outline)
                         '(outline) '())
                     (caddr c)))))
   (menu-cases) '(0 1 2 3 4 5)))

;; Calls say while the kit's parts are a style's: ((part . the style's) ...).
(define (with-parts own say)
  (let ([was (map (lambda (o) (eval (car o))) own)])
    (for-each (lambda (o) (eval `(set! ,(car o) ,(cdr o)))) own)
    (say)
    (for-each (lambda (o w) (eval `(set! ,(car o) ',w))) own was)))

;; Prints what a procedure returns, as numbers.
(define (say-numbers what p . args)
  (call-with-values (lambda () (apply p args))
    (lambda vs (apply say what (map inexact vs)))))

;; The fields, the scroll bars and a table's parts in the style that is on.
;; Dialogs, tooltips and the rest in the style that is on.
(define (say-popups name)
  ((eval 'set-style!) name)
  (say "popups" name)
  (let ([areas (lambda (p . args)
                 (for-each (lambda (a)
                             (apply say (car a) (map inexact (cdr a))))
                           (apply (eval p) args)))]
        [asks "The task and its checklist go, and nothing brings them back. \
               Is it to go all the same, or stay?"])
    (for-each
     (lambda (text)
       (let-values ([(w h) ((eval 'ui-tooltip-size) text)])
         (say "size" (inexact w) (inexact h))
         ((eval 'ui-draw-tooltip) 10 20 w h '() text)))
     (list "Close" "New task\nin To do" asks))
    (for-each
     (lambda (flags hint)
       (let-values ([(w h) ((eval 'ui-radio-size) "By hand" hint #f 200)])
         (say "size" (inexact w) (inexact h))
         ((eval 'ui-draw-radio) 10 20 w h flags "By hand" hint #f)))
     '(() (checked) (hover) (checked focused) (disabled) (disabled checked))
     (list #f #f "Drag them where they should go, one after another" "Short"
           #f #f))
    (for-each
     (lambda (title message labels)
       (let-values ([(w h) ((eval 'ui-dialog-size) title message labels)])
         (say "size" (inexact w) (inexact h))
         (areas 'ui-dialog-areas 10 20 w h labels)
         ((eval 'ui-draw-dialog) 10 20 w h (list (cons 'labels labels)) title
                                 message)))
     '("Delete TASK-12?" "A much longer title than there is any need for")
     (list asks "Short.") '(("Cancel" "Delete") ("OK")))
    ((eval 'ui-draw-scrim) 0 0 1200 800 '())
    (say-numbers "banner" (eval 'ui-banner-height))
    (for-each
     (lambda (w label)
       (areas 'ui-banner-areas 10 20 w 40 "Something has changed" label)
       ((eval 'ui-draw-banner) 10 20 w 40 '() "Something has changed" label))
     '(400 160) '("Reload" #f))
    (let-values ([(w h) ((eval 'ui-calendar-size))])
      (say "size" (inexact w) (inexact h))
      (for-each (lambda (a)
                  (apply say (car a)
                         (map inexact (if (eq? (car a) 'grid)
                                          (append (cdr a) (list (cadddr a)))
                                          (cdr a)))))
                ((eval 'ui-calendar-areas) 10 20 w h))
      ((eval 'ui-draw-calendar) 10 20 w h '() "December 2026"))
    (for-each
     (lambda (flags) ((eval 'ui-draw-day) 40 60 30 28 flags "24"))
     '(() (hover) (selected) (today) (outside) (cursor) (disabled)
       (selected today cursor) (outside hover)))
    ((eval 'ui-draw-panel) 10 20 200 90 '(menu))
    (for-each
     (lambda (flags label)
       ;; what Genera inverts has the label on it, which turns with it
       (eval `(set! label-on
                (list 18 (+ 24 (/ (- 26 (font-line-height 'ui)) 2))
                      (text-fit ,label 176 'ui) 'window-bg 'ui)))
       ((eval 'ui-draw-suggestion) 10 24 192 26 flags label)
       (eval '(set! label-on #f)))
     '(() (hover) (selected) (selected hover) (disabled))
     (list "lib/" "tests/" "README.md"
           "a-name-that-is-longer-than-there-is-any-room-for.ss" "none"))))

;; The charts in the style that is on: only their colors, their text and what
;; they lie on are the style's.
(define (say-charts name)
  ((eval 'set-style!) name)
  (say "charts" name)
  ((eval 'ui-draw-bar-chart) 10 20 200 90 '()
   (list (list '((chart-1 . 5) (chart-2 . 3) (chart-muted-1 . 8)) #f #f #f)
         (list '((chart-1 . 2) (chart-3 . 0) (chart-muted-2 . 14)) 3 #t #f)
         (list '((chart-2 . 30) (chart-1 . 9)) 0 #f #t)
         (list '() #f #t #f))
   33 '((16 . "16.7") (33 . "33.3")))
  ((eval 'ui-draw-bar-chart) 10 20 120 60 '()
   (map (lambda (i) (list (list (cons 'chart-4 (mod (* i 7) 20))) #f #f
                          (= i 60)))
        (iota 70))
   20 '())
  ((eval 'ui-draw-line-chart) 10 20 200 60 '()
   '((chart-5 1 4 2 8 3) (chart-6 0 0 0) (chart-7 3)))
  (for-each
   (lambda (flags) ((eval 'ui-draw-sparkline) 10 20 60 20 flags '(1 3 2 9)))
   '(() (selected)))
  (let ([keys '((chart-1 . "Runs") (chart-8 . "Draws") (chart-level-3 . "Waits")
                (chart-ok . "A longer name"))])
    (let-values ([(w h) ((eval 'ui-legend-size) keys)])
      (say "size" (inexact w) (inexact h)))
    (for-each (lambda (w) ((eval 'ui-draw-legend) 10 20 w 18 '() keys))
              '(400 120)))
  (for-each
   (lambda (k) ((eval 'fill-box) 0 0 8 8 k))
   '(chart-level-1 chart-level-2 chart-level-5 chart-level-7 chart-level-8
     chart-mark chart-share chart-rule chart-flag text-disabled)))

(define long-text
  "one two three four five six seven eight nine ten\neleven, and so on to \
   the end of it")

(define (say-tables name)
  ((eval 'set-style!) name)
  (say "tables" name)
  (let ([areas (lambda (p . args)
                 (for-each (lambda (a)
                             (apply say (car a)
                                    (map inexact (list-head (cdr a) 4))))
                           (apply (eval p) args)))])
    (for-each
     (lambda (flags)
       (areas 'ui-text-box-areas 10 20 180 28 flags)
       ((eval 'ui-draw-field) 10 20 180 28 flags))
     '((field) (field focused) (field hover) (field disabled) (field search)
       (lines)))
    (say-numbers "dropdown" (eval 'ui-dropdown-size) '("Kind" "feature"))
    (for-each
     (lambda (flags)
       ((eval 'ui-draw-dropdown) 10 20 120 28 flags "feature"))
     '(() (hover) (open) (set) (placeholder) (disabled) (focused)
       (hover placeholder) (pressed set)))
    (for-each
     (lambda (flags start size)
       (areas 'ui-scrollbar-areas 200 20 (eval '(ui-scrollbar-width)) 300
              start size)
       ((eval 'ui-draw-scrollbar) 200 20 (eval '(ui-scrollbar-width)) 300
                                  flags start size))
     '(() (hover) (pressed)) '(0 1/4 9/10) '(1/2 1/4 1/10))
    (say-numbers "inset" (eval 'ui-table-cell-inset))
    (for-each
     (lambda (flags label dir)
       ((eval 'ui-draw-table-header) 10 20 90 24 flags label dir))
     '(() (hover) (right) (right) ()) '("Title" "Title" "Size" "Size" "")
     '(#f up down #f #f))
    (for-each
     (lambda (flags) ((eval 'ui-draw-table-row) 10 40 300 28 flags))
     '(() (hover) (selected) (hover selected)))
    (for-each
     (lambda (flags) ((eval 'ui-draw-table-divider) 100 20 24 flags))
     '(() (hover) (pressed)))
    (areas 'ui-tree-areas 10 40 200 28 2)
    (for-each
     (lambda (flags depth)
       ((eval 'ui-draw-tree-row) 10 40 300 28 flags 200 depth))
     '(() (kids) (kids expanded) (kids hover) (kids selected dim) (dim))
     '(0 1 1 2 0 9))
    ((eval 'ui-draw-dim) 10 40 300 28 '(dim))
    ;; a text in its box: how it is scrolled, what of it is selected, its
    ;; caret, and what it says while it is empty
    (for-each
     (lambda (text flags w h lo hi caret dx dy)
       (let* ([a (car ((eval 'ui-text-box-areas) 10 20 w h flags))]
              [lay ((eval 'edit-layout-of)
                    #f text (and (memq 'lines flags) (list-ref a 3)) 0
                    (lambda (s) ((eval 'text-width) s 'ui)) #f)])
         ((eval 'edit-layout-extend!) lay 6)
         (eval `(set! caret-on ,(and (< caret (string-length text))
                                     (string (string-ref text caret)))))
         ((eval 'ui-draw-text-box) 10 20 w h flags lay lo hi caret dx dy
                                   "Say what it is")))
     (list "" "hello" "hello big world" "hello" "a word" long-text long-text
           long-text)
     '((field placeholder) (field) (field focused caret) (field disabled)
       (field search focused caret) (lines) (lines focused caret)
       (lines focused))
     '(180 180 90 180 180 200 200 200) '(28 28 28 28 28 70 70 70)
     '(0 0 2 0 0 0 5 0) '(0 0 9 0 0 0 40 0) '(0 5 9 0 2 0 40 0)
     '(0 0 20 0 0 0 0 0) '(0 0 0 0 0 0 0 20))))

;; A board's parts in the style that is on.
(define (say-boards name)
  ((eval 'set-style!) name)
  (say "boards" name)
  (let ([part eval] [sizes say-numbers])
    (sizes "chip" (part 'ui-chip-size) "desktop" #f)
    ;; a tag that can be removed: its size, and where a press removes it
    (sizes "chip that goes" (part 'ui-chip-size) "desktop" #t)
    (for-each (lambda (a) (apply say (car a) (map inexact (cdr a))))
              ((part 'ui-chip-areas) 30 70 90 21))
    (sizes "avatar" (part 'ui-avatar-size) '() "Pavel Uvarov")
    (sizes "radius" (part 'ui-card-radius))
    (sizes "pad" (part 'ui-card-pad))
    (sizes "column" (part 'ui-board-column-insets))
    (sizes "cards" (part 'ui-board-card-insets))
    (sizes "header" (part 'ui-board-header-height))
    (for-each
     (lambda (flags) ((part 'ui-draw-surface) 10 20 200 300 flags))
     '((well) (toolbar) (footer) (side) (nav) (page) (floating side)))
    (for-each
     (lambda (flags) ((part 'ui-draw-card) 20 60 180 90 flags))
     '(() (hover) (selected) (floating) (hover selected)))
    (for-each
     (lambda (w label flags) ((part 'ui-draw-chip) 30 70 w 21 flags label))
     '(80 60 30 90) '("desktop" "a long tag, cut" "gpu" "core")
     '(() (last) () (last)))
    ;; a tag that can be removed, and under the pointer too
    (for-each
     (lambda (flags) ((part 'ui-draw-chip) 30 70 90 21 flags "render"))
     '((removable) (removable hover)))
    (for-each
     (lambda (who) ((part 'ui-draw-avatar) 150 64 22 22 '() who))
     '("Claude" "Pavel Uvarov" "ada"))
    (for-each
     (lambda (mark ink) ((part 'ui-draw-mark) 40 50 12 mark ink))
     '((level 1 4) (level 3 4) (level 4 4) circle diamond square blocked dot)
     '(text-faint orange red red accent text-dim orange green))
    (for-each
     (lambda (when) ((part 'ui-draw-due) 40 90 70 "Overdue 3 d" when 'ui-small))
     '(past today #f))
    (for-each
     (lambda (frac) ((part 'ui-draw-progress) 40 100 32 13 '() frac))
     '(0 1/4 1))
    (for-each
     (lambda (flags n)
       ((part 'ui-draw-board-column) 10 20 200 300 flags "In progress" n
                                     'accent "No tasks"))
     '(() (empty)) '(12 0))
    ((part 'ui-draw-board-slot) 20 60 180 90)
    (for-each
     (lambda (flags last?)
       ((part 'ui-draw-board-link) 20 60 160 90 flags 10 last?))
     '(() (selected) ()) '(#f #f #t))))

;; Three notices, one too long for the screen, as a style shows them.
(define (say-toasts name boxes draw)
  ((eval 'set-style!) name)
  (say "toasts" name)
  (let ([bs (boxes)])
    (for-each
     (lambda (b)
       (apply say "toast" (map inexact (list-head (vector->list b) 4))))
     bs)
    (draw bs)))

(define (say-frames name)
  (invoke-library (list 'schevana 'styles name))
  ((eval 'set-style!) name)
  (for-each (lambda (f)
              (take-library! (format "schevana/styles/~a.sls" f)))
            (cond [(assq name frame-files) => cdr] [else (list name)]))
  (let* ([theme-part (eval 'theme-part)]
         ;; the style's own procedure, as it is defined here
         [part (lambda (key)
                 (let ([n (car (style-gives name key))])
                   (and n (symbol? n) (not (eq? n 'frame-over*)) (eval n))))])
    (for-each
     (lambda (c n)
       (apply
        (lambda (app title w h max? covered? pop-up? icon? focus hover press)
          (let ([win (make-fw app title w h max? covered? pop-up? icon?)])
            (say "frame" name n)
            (let-values ([(l t r b)
                          (if (part 'frame-insets)
                              ((part 'frame-insets) win)
                              (values 0 ((eval 'title-height)) 0 0))])
              (for-each (lambda (v) (say "inset" (inexact v)))
                        (list l t r b)))
            (when (part 'frame-regions)
              (for-each (lambda (r)
                          (apply say (car r) (map inexact (cdr r))))
                        ((part 'frame-regions) win)))
            (when (part 'frame-radius)
              (say "radius" (inexact ((part 'frame-radius) win))))
            (when (part 'frame-under)
              ((part 'frame-under) win 10 20 w h focus hover press))
            (when (part 'frame-over)
              ((part 'frame-over) win 10 20 w h focus hover press))))
        c))
     frame-cases (iota (length frame-cases)))))

;; What the style named gives for key, or its parent does, as a list: a
;; part's name or #f.
(define (style-gives name key)
  (let* ([x (let find ([x (library-forms (format "schevana/styles/~a.sls"
                                                 name))])
              (cond [(not (pair? x)) #f]
                    [(eq? (car x) 'define-style) x]
                    [else (or (find (car x)) (find (cdr x)))]))]
         [given (cdddr x)])
    (let ([at (member (list 'quote key) given)])
      (cond [at (list (cadr (cadr at)))]
            [(member ''parent given)
             => (lambda (p) (style-gives (cadr (cadr p)) key))]
            [else '(#f)]))))

;;; ------------------------------------------------------------- scenarios

(define (say . xs)
  (for-each (lambda (x)
              (printf "~a " (cond [(flonum? x) (n2 x)]
                                  [(boolean? x) (if x "true" "false")]
                                  [else x])))
            xs)
  (newline))

(define (upto n f) (do ([i 0 (+ i 1)]) ((= i n)) (f i)))

(define scenarios
  `((prism .
     ,(lambda ()
        (for-each take-library!
                  '("games/prism-relay/board.sls"
                    "games/prism-relay/solver.sls"
                    "games/prism-relay/generator.sls"))
        (upto 16
          (lambda (n)
            (let* ([c (prism-generate n)] [b (prism-chamber-start c)]
                   [cols (prism-chamber-cols c)]
                   [turned (string-copy b)])
              (say n cols (prism-chamber-rows c) b (prism-chamber-par c)
                   (prism-chamber-routes c))
              (for-each (lambda (i) (say "turn" i)
                          (string-set! turned i
                                       (prism-turned (string-ref turned i))))
                        (prism-chamber-solution c))
              (let ([rays (prism-trace turned cols)])
                (say "solved" (prism-solved? turned rays)
                     (or (prism-ring-at b) -1))
                (vector-for-each
                 (lambda (w) (say "ray" (fxand w #xffffff) (fxsrl w 24)))
                 (list->vector (fxvector->list rays))))
              (upto (string-length b)
                (lambda (i)
                  (say "near" i (or (prism-next-optic b i 1) -1)
                       (or (prism-next-optic b i -1) -1)
                       (or (prism-optic-toward b cols i 0) -1)
                       (or (prism-optic-toward b cols i 1) -1)
                       (or (prism-optic-toward b cols i 2) -1)
                       (or (prism-optic-toward b cols i 3) -1)))))))))
    (glass .
     ,(lambda ()
        (for-each take-library! '("games/prism-relay/board.sls"
                                  "games/prism-relay/solver.sls"
                                  "games/prism-relay/generator.sls"))
        (let* ([c (prism-generate 9)]
               [rays (prism-trace (prism-chamber-start c)
                                  (prism-chamber-cols c))])
          (words-of-32!)
          (take-library! "games/prism-relay/glass.sls")
          (say "ease" (prism-swing-ease 0.25) (prism-swing-ease 0.9))
          (for-each
           (lambda (solved surge burst swing)
             (upto 40
               (lambda (j)
                 (upto 40
                   (lambda (i)
                     (pixel (prism-glass (* i 5) (* j 3) rays 7 5 30.0 3 5 1.25
                                         4 swing surge solved 20 burst)))))))
           '(0 1 1) '(-1.0 3.0 12.0) '(-1.0 -1.0 0.3) '(0.0 0.4 1.0)))))
    (rings .
     ,(lambda ()
        (words-of-32!)
        (take-library! "demo/rings.sls")
        ;; near the start, and when the Julia set has an inside
        (for-each
         (lambda (t)
           (upto 30
             (lambda (j)
               (upto 30
                 (lambda (i)
                   (let ([x (* i 7)] [y (* j 6)])
                     (pixel (rings-ripples x y 210 180 t 60.0 70.0))
                     (pixel (rings-plasma x y 210 180 t))
                     (pixel (rings-julia x y 210 180 t))
                     (pixel (rings-metaballs x y 210 180 t 60.0 70.0))
                     (pixel (rings-cells x y 210 180 t))
                     (pixel (rings-fire x y 210 180 t))))))))
         '(1.5 3.4 20.0 100.0))))
    (frames .
     ,(lambda ()
        (frame-world!)
        (for-each say-frames
                  '(slab spine windows mac lambda fold draft cons halo reticle
                    curses genera cadr interlisp open-look adwaita gnome))))
    (bars .
     ,(lambda ()
        (frame-world!)
        (for-each invoke-library '((schevana desktop topbar)
                                   (schevana styles cons)
                                   (schevana styles adwaita)
                                   (schevana styles gnome)
                                   (schevana styles genera)
                                   (schevana styles cadr)))
        (bar-world!)
        (for-each take-library! '("schevana/desktop/topbar.sls"
                                  "schevana/desktop/taskbar.sls"
                                  "schevana/styles/cons/cells.sls"
                                  "schevana/styles/cons/widgets.sls"
                                  "schevana/styles/cons/desktop.sls"
                                  "schevana/styles/gnome.sls"
                                  "schevana/styles/genera.sls"))
        (eval '(define (gnome-clock-text) "Dec 24  10:20"))
        (eval '(define (genera-who-state) ""))
        (say-bars 'spine '((topbar-areas draw-topbar)
                           (taskbar-areas draw-taskbar)))
        (say-bars 'cons '((topbar-areas cons-draw-topbar)
                          (cons-taskbar-areas cons-draw-taskbar)))
        (say-bars 'gnome '((gnome-topbar-areas gnome-draw-topbar)
                           (gnome-taskbar-areas gnome-draw-taskbar)))
        (for-each (lambda (s)
                    (say-bars s '((#f #f) (genera-who-line-areas
                                           genera-draw-who-line))))
                  '(genera cadr))))
    (controls .
     ,(lambda ()
        (frame-world!)
        (for-each invoke-library '((schevana styles adwaita)
                                   (schevana styles cons)
                                   (schevana styles genera)
                                   (schevana styles cadr)
                                   (schevana styles open-look)))
        (eval '(define (draw-shadow x y w h r size)
                 (shape "shadow" (list x y w h r size) 0)))
        ;; the kit's parts, and then what the styles put in their place
        (take-library! "schevana/kits/px.sls")
        (for-each   ; its procedures: its tables need more of the kit
         (lambda (x)
           (when (and (pair? x) (memq (car x) '(define define-part))
                      (pair? (cadr x)))
             (eval x)))
         (library-forms "schevana/kits/ui.sls"))
        (frame-words!)
        (for-each
         (lambda (d) (eval d))
         '((define plain-focus ui-draw-focus)
           (define ui-button-size* ui-button-size)))
        (let ([plain '((button ui-draw-button ui-button-size)
                       (slider ui-draw-slider #f)
                       (mark ui-draw-checkbox ui-checkbox-size)
                       (mark ui-draw-toggle ui-toggle-size)
                       (tab ui-draw-tab ui-tabs-size))])
          (say-controls 'spine plain)
          (for-each take-library! '("schevana/styles/open-look/fonts.sls"
                                    "schevana/styles/open-look.sls"))
          (say-controls 'open-look
                        '((button open-look-button open-look-button-size)))
          (for-each take-library! '("schevana/styles/adwaita/colors.sls"
                                    "schevana/styles/adwaita/text.sls"
                                    "schevana/styles/adwaita/controls.sls"))
          (say-controls 'adwaita
            '((button adwaita-button adwaita-button-size)
              (slider adwaita-slider #f)
              (mark adwaita-checkbox adwaita-checkbox-size)
              (mark adwaita-toggle adwaita-toggle-size)
              (tab adwaita-tab adwaita-tabs-size)))
          (for-each take-library! '("schevana/styles/cons/cells.sls"
                                    "schevana/styles/cons/widgets.sls"))
          (say-controls 'cons
            '((button cons-button cons-button-size)
              (slider cons-slider #f)
              (mark cons-checkbox cons-checkbox-size)
              (mark cons-toggle cons-checkbox-size)
              (tab cons-tab cons-tabs-size)))
          (for-each take-library! '("schevana/styles/genera.sls"
                                    "schevana/styles/cadr.sls"))
          (eval '(set! ui-draw-focus genera-focus))
          (for-each
           (lambda (style slider)
             (say-controls style
               `((button genera-button genera-button-size)
                 (slider ,slider #f)
                 (mark genera-checkbox genera-checkbox-size)
                 (mark genera-toggle genera-toggle-size)
                 (tab genera-tab genera-tabs-size))))
           '(genera cadr) '(genera-slider cadr-slider)))))
    (menus .
     ,(lambda ()
        (frame-world!)
        (for-each invoke-library '((schevana desktop menu)
                                   (schevana styles adwaita)
                                   (schevana styles gnome)
                                   (schevana styles cons)
                                   (schevana styles curses)
                                   (schevana styles interlisp)
                                   (schevana styles genera)
                                   (schevana styles cadr)
                                   (schevana styles slab)
                                   (schevana styles spine)
                                   (schevana styles windows)
                                   (schevana styles mac)
                                   (schevana styles lambda)
                                   (schevana styles fold)
                                   (schevana styles draft)
                                   (schevana styles halo)
                                   (schevana styles reticle)
                                   (schevana styles open-look)))
        (eval '(import (only (schevana base) clamp string-suffix?)
                       (schevana kits menu)))
        (for-each
         eval
         '((define *hover* #f)
           (define *toasts*
             (list (vector 0 "Saved shot.png" 'accent)
                   (vector 0 "Sources reloaded" 'green)
                   (vector 0 (apply string-append
                                    (make-list 30 "Went wrong. "))
                           'red)))
           (define (screen-w) 1200)
           (define (screen-h) 800)
           (define (desktop-rect) (values 0 28 1200 734))
           (define (draw-shadow x y w h r size)
             (shape "shadow" (list x y w h r size) 0))))
        (take-library! "schevana/kits/px.sls")
        (for-each
         (lambda (path)
           (for-each
            (lambda (x)
              (when (and (pair? x) (memq (car x) '(define define-part))
                         (pair? (cadr x)))
                (eval x)))
            (library-forms path)))
         '("schevana/kits/ui.sls" "schevana/desktop/menu.sls"
           "schevana/desktop/toasts.sls"))
        (frame-words!)
        ;; what measures text, by the stand-in sizes
        (for-each (lambda (x)
                    (when (and (pair? x) (eq? (car x) 'define)
                               (pair? (cadr x))
                               (memq (caadr x)
                                     '(menu-label-width menu-icon-size)))
                      (eval x)))
                  (library-forms "schevana/kits/menu.sls"))
        ;; (its key's font is the menu's: Genera shows none)
        (eval '(define (menu-key-font) (theme 'menu-font)))
        ;; a block caret is a box of ink here, not the cell inverted
        (eval '(define (px-invert x y w h) (fill-box x y w h 'text)))
        (let ([plain (lambda (s)
                       (say-menus s (eval 'menu-areas) (eval 'draw-menu))
                       (say-toasts s (eval 'toast-boxes)
                                   (eval 'draw-toasts)))])
          (for-each plain '(slab spine windows mac lambda fold draft halo
                            reticle curses open-look))
          (take-library! "schevana/styles/interlisp.sls")
          (eval '(define (ui-draw-panel x y w h flags)
                   (interlisp-panel x y w h flags)))
          (say-menus 'interlisp (eval 'interlisp-menu-areas)
                     (eval 'interlisp-draw-menu))
          (say-toasts 'interlisp (eval 'toast-boxes) (eval 'draw-toasts))
          (for-each take-library! '("schevana/styles/adwaita/colors.sls"
                                    "schevana/styles/adwaita/text.sls"
                                    "schevana/styles/adwaita/controls.sls"
                                    "schevana/styles/adwaita/popups.sls"
                                    "schevana/styles/gnome.sls"))
          (for-each
           eval
           '((define (ui-draw-panel x y w h flags)
               (adwaita-panel x y w h flags))
             (define (ui-draw-highlight x y w h flags)
               (adwaita-highlight x y w h flags))
             (define (ui-draw-separator x y w h flags)
               (adwaita-separator x y w h flags))))
          (say-menus 'gnome (eval 'gnome-menu-areas) (eval 'gnome-draw-menu))
          (say-toasts 'gnome (eval 'gnome-toast-boxes)
                      (eval 'gnome-draw-toasts))
          (eval `(define (ui-draw-app-icon x y s flags app)
                   (',(lambda (x y s) (shape "icon" (list x y s) 'text))
                    x y s)))
          (say-grid)
          (plain 'adwaita)
          (for-each take-library! '("schevana/styles/cons/cells.sls"
                                    "schevana/styles/cons/widgets.sls"
                                    "schevana/styles/cons/popups.sls"
                                    "schevana/styles/cons/desktop.sls"))
          (for-each
           eval
           '((define (ui-draw-panel x y w h flags) (cons-panel x y w h flags))
             (define (ui-draw-field x y w h flags)
               (cons-ring! x y w h 'accent 2))
             (define (ui-text-box-areas x y w h flags)
               (let ([m (cons-mark-room)])
                 (list (list 'edit (+ x m) y (max 0 (- w m m)) h))))))
          (say-menus 'cons (eval 'cons-menu-areas) (eval 'cons-draw-menu))
          (say-toasts 'cons (eval 'cons-toast-boxes) (eval 'cons-draw-toasts))
          (take-library! "schevana/styles/genera.sls")
          (for-each
           eval
           '((define (ui-draw-panel x y w h flags)
               (genera-panel x y w h flags))
             (define (ui-draw-highlight x y w h flags)
               (genera-highlight x y w h flags))
             (define (ui-draw-separator x y w h flags)
               (genera-separator x y w h flags))))
          (plain 'genera)
          (plain 'cadr))))
    (boards .
     ,(lambda ()
        (frame-world!)
        (for-each invoke-library '((schevana styles adwaita)
                                   (schevana styles gnome)
                                   (schevana styles cons)
                                   (schevana styles curses)
                                   (schevana styles halo)
                                   (schevana styles interlisp)
                                   (schevana styles genera)
                                   (schevana styles cadr)))
        (eval '(import (only (schevana base) plist-ref string-split)))
        (take-library! "schevana/kits/px.sls")
        (for-each   ; its procedures: its tables need more of the kit
         (lambda (x)
           (when (and (pair? x) (memq (car x) '(define define-part))
                      (pair? (cadr x)))
             (eval x)))
         (library-forms "schevana/kits/ui.sls"))
        (frame-words!)
        ;; (by the fonts' stand-in sizes, as all else here)
        (eval '(define (ui-small-glyph-size)
                 (if (theme 'adwaita?)
                     12
                     (exact (round (* 4/5 (font-line-height 'ui-small)))))))
        (for-each say-boards '(spine curses halo interlisp))
        (for-each take-library! '("schevana/styles/adwaita/colors.sls"
                                  "schevana/styles/adwaita/text.sls"
                                  "schevana/styles/adwaita/controls.sls"
                                  "schevana/styles/adwaita/fields.sls"
                                  "schevana/styles/adwaita/popups.sls"))
        ;; a part the kit calls is the style's, once the style is on
        (let ([in-style (lambda (name own)
                          (with-parts own (lambda () (say-boards name))))]
              [gnome '((ui-draw-surface . adwaita-surface)
                       (ui-draw-chip . adwaita-chip)
                       (ui-chip-size . adwaita-chip-size)
                       (ui-draw-avatar . adwaita-avatar)
                       (ui-draw-progress . adwaita-progress)
                       (ui-draw-card . adwaita-card)
                       (ui-card-radius . adwaita-card-radius))])
          (in-style 'adwaita gnome)
          (in-style 'gnome gnome)
          (for-each take-library! '("schevana/styles/cons/cells.sls"
                                    "schevana/styles/cons/widgets.sls"
                                    "schevana/styles/cons/popups.sls"
                                    "schevana/styles/cons/board.sls"))
          (in-style 'cons
            '((ui-draw-surface . cons-surface) (ui-draw-chip . cons-chip)
              (ui-chip-size . cons-chip-size) (ui-draw-card . cons-card)
              (ui-chip-areas . cons-chip-areas)
              (ui-draw-avatar . cons-avatar)
              (ui-draw-progress . cons-progress)
              (ui-board-column-insets . cons-board-column-insets)
              (ui-board-card-insets . cons-board-card-insets)
              (ui-board-header-height . cons-board-header-height)
              (ui-card-pad . cons-card-pad)
              (ui-draw-board-link . cons-board-link)
              (ui-draw-board-column . cons-board-column)
              (ui-draw-board-slot . cons-board-slot)))
          (eval '(import (schevana styles genera font-5x5)))
          (for-each take-library! '("schevana/styles/genera.sls"
                                    "schevana/styles/cadr.sls"))
          (eval '(define ui-draw-mark* ui-draw-mark))
          (for-each
           (lambda (name progress)
             (in-style name
               `((ui-draw-surface . genera-surface)
                 (ui-draw-chip . genera-chip)
                 (ui-chip-size . genera-chip-size)
                 (ui-chip-areas . genera-chip-areas)
                 (ui-draw-card . genera-card)
                 (ui-draw-avatar . genera-avatar)
                 (ui-avatar-size . genera-avatar-size)
                 (ui-draw-progress . ,progress)
                 (ui-draw-mark . genera-mark) (ui-draw-due . genera-due)
                 (ui-draw-board-slot . genera-board-slot))))
           '(genera cadr) '(genera-progress cadr-progress)))))
    (edit .
     ,(lambda ()
        (eval '(import (schevana kits edit)))
        ;; the same keys, chosen by the same numbers, on each side
        (eval
         '(let* ([seed 7]
                [pick (lambda (n)
                        (set! seed (mod (+ (* seed 16807) 11) 2147483647))
                        (mod (div seed 64) n))]
                [measure (lambda (s) (* 7 (string-length s)))]
                [keys '#(left right home end up down page-up page-down
                         backspace delete)]
                [bits '#("a" "word " "- " "\n" "λ" "(set-title! w)" " " "é, "
                         "averyverylongwordindeed" "\tb\x7;c")]
                [shown (lambda (s)
                         (list->string
                          (map (lambda (c) (if (char=? c #\newline) #\| c))
                               (string->list s))))]
                [tell
                 (lambda (e lay)
                   (let ([i (edit-caret e)])
                     (say "edit" i (edit-anchor e) (edit-row-at lay i)
                          (inexact (edit-caret-x lay i)) (shown (edit-text e)))
                     (let-values ([(lo hi) (edit-word-bounds (edit-text e) i)]
                                  [(a b) (edit-line-bounds (edit-text e) i)])
                       (say "at" lo hi a b))))])
           (for-each
            (lambda (width rounds)
              (let loop ([k 0] [e (edit-at "hello big-world of text" 5)]
                         [lay #f])
                (when (< k rounds)
                  (let* ([lay (edit-layout-of lay (edit-text e) width 0 measure
                                              (edit-change e))]
                         [what (pick 10)] [mods (pick 4)]
                         [e2 (case what
                               [(0 1 2)
                                (let* ([b (vector-ref bits (pick 10))]
                                       [lines? (< (pick 5) 4)])
                                  (edit-insert e (edit-clean b lines?)
                                               400))]
                               [(3) (let ([r (pick 12)])
                                      (edit-layout-extend! lay r)
                                      (edit-move
                                       e (edit-index-at
                                          lay
                                          (min r (- (edit-layout-count lay) 1))
                                          (* 5 (pick 40)))
                                       (odd? mods)))]
                               [else
                                (edit-key e (vector-ref keys (pick 10))
                                          (append (if (odd? mods) '(shift) '())
                                                  (if (> mods 1) '(ctrl) '()))
                                          lay 3)])]
                         [lay (edit-layout-of lay (edit-text e2) width 0
                                              measure (edit-change e2))])
                    (tell e2 lay)
                    (loop (+ k 1) e2 lay))))
              (say "seed" seed))
            '(100 64 #f 5) '(500 400 200 60))))))
    (tables .
     ,(lambda ()
        (frame-world!)
        (for-each invoke-library '((schevana styles adwaita)
                                   (schevana styles gnome)
                                   (schevana styles cons)
                                   (schevana styles curses)
                                   (schevana styles mac)
                                   (schevana styles interlisp)
                                   (schevana styles genera)
                                   (schevana styles cadr)))
        (eval '(import (only (schevana base) clamp plist-ref string-suffix?)
                       (schevana kits edit)))
        (take-library! "schevana/kits/px.sls")
        ;; a block caret is a box of ink here, with its character again
        (for-each
         eval
         '((define caret-on #f)
           (define (px-invert x y w h)
             (fill-box x y w h 'text)
             (when caret-on (draw-text x y caret-on 'window-bg 'ui)))))
        (for-each   ; its procedures: its tables need more of the kit
         (lambda (x)
           (when (and (pair? x) (memq (car x) '(define define-part))
                      (pair? (cadr x)))
             (eval x)))
         (library-forms "schevana/kits/ui.sls"))
        (frame-words!)
        (for-each
         eval
         '((define (ui-small-glyph-size)
             (if (theme 'adwaita?)
                 12
                 (exact (round (* 4/5 (font-line-height 'ui-small))))))
           (define (text-widest texts font)
             (fold-left (lambda (w t) (max w (text-width t font))) 0 texts))
           ;; a face is its role here, so its slant is not told
           (define (genera-italic-of f) f)))
        (for-each say-tables '(spine curses mac))
        (take-library! "schevana/styles/interlisp.sls")
        (with-parts '((ui-draw-scrollbar . interlisp-scrollbar))
          (lambda () (say-tables 'interlisp)))
        (for-each take-library! '("schevana/styles/adwaita/colors.sls"
                                  "schevana/styles/adwaita/text.sls"
                                  "schevana/styles/adwaita/controls.sls"
                                  "schevana/styles/adwaita/fields.sls"
                                  "schevana/styles/adwaita/popups.sls"))
        (with-parts '((ui-draw-field . adwaita-field)
                      (ui-text-box-areas . adwaita-text-box-areas)
                      (ui-draw-dropdown . adwaita-dropdown)
                      (ui-dropdown-size . adwaita-dropdown-size)
                      (ui-draw-scrollbar . adwaita-scrollbar)
                      (ui-scrollbar-areas . adwaita-scrollbar-areas)
                      (ui-draw-table-header . adwaita-table-header)
                      (ui-draw-table-row . adwaita-table-row)
                      (ui-draw-table-divider . adwaita-table-divider)
                      (ui-table-cell-inset . adwaita-table-cell-inset))
          (lambda () (for-each say-tables '(adwaita gnome))))
        (for-each take-library! '("schevana/styles/cons/cells.sls"
                                  "schevana/styles/cons/widgets.sls"
                                  "schevana/styles/cons/popups.sls"
                                  "schevana/styles/cons/board.sls"))
        (with-parts '((ui-draw-field . cons-field)
                      (ui-text-box-areas . cons-text-box-areas)
                      (ui-draw-dropdown . cons-dropdown)
                      (ui-dropdown-size . cons-dropdown-size)
                      (ui-draw-scrollbar . cons-scrollbar)
                      (ui-scrollbar-areas . cons-scrollbar-areas)
                      (ui-draw-table-header . cons-table-header)
                      (ui-draw-table-row . cons-table-row)
                      (ui-draw-tree-row . cons-tree-row)
                      (ui-table-cell-inset . cons-table-cell-inset))
          (lambda () (say-tables 'cons)))
        (for-each take-library! '("schevana/styles/genera.sls"
                                  "schevana/styles/cadr.sls"))
        (eval '(define (genera-italic-of f) f))
        (for-each
         (lambda (name bar bar-areas)
           (with-parts `((ui-draw-field . genera-field)
                         (ui-text-box-areas . genera-text-box-areas)
                         (ui-draw-dropdown . genera-dropdown)
                         (ui-dropdown-size . genera-dropdown-size)
                         (ui-draw-scrollbar . ,bar)
                         (ui-scrollbar-areas . ,bar-areas)
                         (ui-draw-table-header . genera-table-header)
                         (ui-draw-table-row . genera-table-row)
                         (ui-draw-tree-row . genera-tree-row)
                         (ui-draw-dim . genera-dim)
                         (ui-draw-focus . genera-focus))
             (lambda () (say-tables name))))
         '(genera cadr) '(genera-scrollbar cadr-scrollbar)
         '(genera-scrollbar-areas cadr-scrollbar-areas))))
    (popups .
     ,(lambda ()
        (frame-world!)
        (for-each invoke-library '((schevana styles adwaita)
                                   (schevana styles gnome)
                                   (schevana styles cons)
                                   (schevana styles curses)
                                   (schevana styles mac)
                                   (schevana styles interlisp)
                                   (schevana styles genera)
                                   (schevana styles cadr)))
        (eval '(import (only (schevana base) clamp plist-ref string-suffix?)
                       (schevana kits edit)))
        (eval '(define (draw-shadow x y w h r size)   ; none of no size
                 (when (> size 0)
                   (shape "shadow" (list x y w h r size) 0))))
        (take-library! "schevana/kits/px.sls")
        ;; a block caret is a box of ink here, with its character again
        (for-each
         eval
         '((define caret-on #f)
           (define label-on #f)
           (define (px-invert x y w h)
             (fill-box x y w h 'text)
             (when caret-on (draw-text x y caret-on 'window-bg 'ui))
             (when label-on (apply draw-text label-on)))))
        (for-each   ; its procedures: its tables need more of the kit
         (lambda (x)
           (when (and (pair? x) (memq (car x) '(define define-part))
                      (pair? (cadr x)))
             (eval x)))
         (library-forms "schevana/kits/ui.sls"))
        (frame-words!)
        (for-each
         eval
         '((define (ui-small-glyph-size)
             (if (theme 'adwaita?)
                 12
                 (exact (round (* 4/5 (font-line-height 'ui-small))))))
           (define (text-widest texts font)
             (fold-left (lambda (w t) (max w (text-width t font))) 0 texts))
           (define ui-button-size* ui-button-size)
           ;; a face is its role here, so its slant is not told
           (define (genera-italic-of f) f)))
        (for-each say-popups '(spine curses mac))
        (take-library! "schevana/styles/interlisp.sls")
        (with-parts '((ui-draw-panel . interlisp-panel))
          (lambda () (say-popups 'interlisp)))
        (for-each take-library! '("schevana/styles/adwaita/colors.sls"
                                  "schevana/styles/adwaita/text.sls"
                                  "schevana/styles/adwaita/controls.sls"
                                  "schevana/styles/adwaita/fields.sls"
                                  "schevana/styles/adwaita/popups.sls"
                                  "schevana/styles/adwaita/pages.sls"))
        (with-parts '((ui-draw-panel . adwaita-panel)
                      (ui-draw-suggestion . adwaita-suggestion)
                      (ui-draw-tooltip . adwaita-tooltip)
                      (ui-tooltip-size . adwaita-tooltip-size)
                      (ui-draw-radio . adwaita-radio)
                      (ui-radio-size . adwaita-radio-size)
                      (ui-draw-dialog . adwaita-dialog)
                      (ui-dialog-size . adwaita-dialog-size)
                      (ui-dialog-areas . adwaita-dialog-areas)
                      (ui-draw-scrim . adwaita-scrim)
                      (ui-draw-banner . adwaita-banner)
                      (ui-banner-height . adwaita-banner-height)
                      (ui-draw-calendar . adwaita-calendar)
                      (ui-draw-day . adwaita-day)
                      (ui-button-size . adwaita-button-size))
          (lambda () (for-each say-popups '(adwaita gnome))))
        (for-each take-library! '("schevana/styles/cons/cells.sls"
                                  "schevana/styles/cons/widgets.sls"
                                  "schevana/styles/cons/popups.sls"
                                  "schevana/styles/cons/board.sls"))
        (with-parts '((ui-draw-panel . cons-panel)
                      (ui-draw-highlight . cons-highlight)
                      (ui-draw-tooltip . cons-tooltip)
                      (ui-tooltip-size . cons-tooltip-size)
                      (ui-draw-dialog . cons-dialog)
                      (ui-dialog-size . cons-dialog-size)
                      (ui-dialog-areas . cons-dialog-areas)
                      (ui-draw-scrim . cons-scrim)
                      (ui-draw-day . cons-day)
                      (ui-button-size . cons-button-size))
          (lambda () (say-popups 'cons)))
        (for-each take-library! '("schevana/styles/genera.sls"
                                  "schevana/styles/cadr.sls"))
        (eval '(define (genera-italic-of f) f))
        (eval '(define ui-draw-radio* ui-draw-radio))
        (with-parts '((ui-draw-panel . genera-panel)
                      (ui-draw-highlight . genera-highlight)
                      (ui-draw-highlight-over . genera-highlight-over)
                      (ui-draw-tooltip . genera-tooltip)
                      (ui-tooltip-size . genera-tooltip-size)
                      (ui-draw-radio . genera-radio)
                      (ui-draw-dialog . genera-dialog)
                      (ui-dialog-size . genera-dialog-size)
                      (ui-dialog-areas . genera-dialog-areas)
                      (ui-draw-scrim . genera-scrim)
                      (ui-draw-banner . genera-banner)
                      (ui-draw-calendar . genera-calendar)
                      (ui-calendar-size . genera-calendar-size)
                      (ui-calendar-areas . genera-calendar-areas)
                      (ui-draw-day . genera-day)
                      (ui-draw-focus . genera-focus)
                      (ui-button-size . genera-button-size))
          (lambda () (for-each say-popups '(genera cadr))))))
    (hues .
     ,(lambda ()
        (eval '(import (only (schevana base) clamp)))
        (take-library! "schevana/kits/color.sls")
        (for-each
         (lambda (c)
           (let-values ([(h s l) ((eval 'color->hsl) c)])
             (say "hsl" c (inexact h) (inexact s) (inexact l))))
         (append '(0 #xffffff #x808080 #xff0000 #x00ff00 #x0000ff
                   #xff00ff)
                 (map (lambda (i) (mod (* (+ i 1) 7919 613) #x1000000))
                      (iota 200))))
        (do ([h 0 (+ h 23)]) ((> h 380))
          (for-each
           (lambda (s)
             (for-each (lambda (l)
                         (say "color" ((eval 'color-from-hsl)
                                       (inexact h) s l)))
                       '(0.0 0.21 0.5 0.83 1.0)))
           '(0.0 0.37 1.0)))))
    (charts .
     ,(lambda ()
        (frame-world!)
        (for-each invoke-library '((schevana styles adwaita)
                                   (schevana styles cons)
                                   (schevana styles genera)
                                   (schevana styles cadr)
                                   (schevana styles interlisp)))
        (take-library! "schevana/kits/px.sls")
        (for-each   ; its procedures: its tables need more of the kit
         (lambda (x)
           (when (and (pair? x) (memq (car x) '(define define-part))
                      (pair? (cadr x)))
             (eval x)))
         (library-forms "schevana/kits/ui.sls"))
        (frame-words!)
        (eval '(define (text-widest texts font)
                 (fold-left (lambda (w t) (max w (text-width t font))) 0
                            texts)))
        (for-each say-charts '(spine interlisp))
        (for-each take-library! '("schevana/styles/adwaita/colors.sls"
                                  "schevana/styles/adwaita/text.sls"
                                  "schevana/styles/adwaita/controls.sls"))
        (with-parts '((ui-draw-surface . adwaita-surface)
                      (ui-text-y . adwaita-text-y))
          (lambda () (say-charts 'adwaita)))
        (for-each take-library! '("schevana/styles/cons/cells.sls"
                                  "schevana/styles/cons/widgets.sls"))
        (with-parts '((ui-draw-surface . cons-surface))
          (lambda () (say-charts 'cons)))
        (for-each take-library! '("schevana/styles/genera.sls"
                                  "schevana/styles/cadr.sls"))
        (with-parts '((ui-draw-surface . genera-surface))
          (lambda () (for-each say-charts '(genera cadr))))))
    (cards .
     ,(lambda ()
        (frame-world!)
        (eval '(import (only (schevana base) list-index plist-ref string-join
                             string-split)
                       (schevana kits edit)))
        (for-each
         (lambda (path)
           (for-each   ; its procedures: its tables need more of the world
            (lambda (x)
              (when (and (pair? x)
                         (or (eq? (car x) 'define-record-type)
                             (and (memq (car x) '(define define-part))
                                  (pair? (cadr x)))
                             (member (list-head x (min 2 (length x)))
                                     '((define tasks-priorities)
                                       (define tasks-statuses)
                                       (define tasks-kinds)
                                       (define ui-month-names)))))
                (eval x)))
            (library-forms path)))
         '("schevana/kits/ui.sls" "schevana/apps/tasks.sls"))
        (frame-words!)
        (let ([task (lambda (id title status kind priority who tags due checks)
                      ((eval 'make-task) id title "" status kind priority who
                                         tags due checks '() 0 0))]
              [checks (lambda (done n)
                        (map (lambda (i) (cons "a step" (< i done)))
                             (iota n)))])
          ((eval 'set-style!) 'spine)
          (for-each
           (lambda (name)
             (say "glyph" name)
             ((eval 'ui-draw-glyph) 10 20 16 12 '(hover) name))
           '(check cross plus minus chevron-down chevron-up chevron-left
             chevron-right up down left right search home
             file folder drive expand globe box gear))
          (for-each
           (lambda (kind)
             (for-each
              (lambda (flag)
                (say "environment" kind flag)
                ((eval 'ui-draw-env-icon) 10 20 16 (list flag) kind))
              '(hover dim)))
           '(root thread sandbox world private pure none))
          (for-each
           (lambda (x)
             (when (and (pair? x)
                        (or (and (eq? (car x) 'define) (pair? (cadr x))
                                 (eq? (caadr x) 'envs-draw-app-icon))
                            (and (eq? (car x) 'define-syntax)
                                 (eq? (cadr x) 'ui-icon-grid))))
               (eval x)))
           (append (library-forms "schevana/kits/ui.sls")
                   (library-forms "schevana/apps/envs.sls")))
          (say "environments")
          ((eval 'envs-draw-app-icon) 10 20 32 '())
          (for-each
           (lambda (t w flags)
             (let-values ([(cw ch) ((eval 'tasks-card-size) w t)])
               (say "card" (inexact ch))
               ((eval 'tasks-draw-card) 20 30 w ch flags t '(2026 12 24))))
           (list
            (task 1 "Plan" 'todo 'chore 'low #f '() #f '())
            (task 2 "Fix the menu that opens in the wrong place at times"
                  'doing 'bug 'urgent "Pavel Uvarov" '("ui" "desktop")
                  '(2026 12 22) (checks 1 3))
            (task 3 "" 'done 'feature 'high "Claude" '("gpu") '(2026 12 24)
                  (checks 2 2))
            (task 14 (string-append
                      "A title of many words, which goes on for longer than "
                      "the three lines that a card has room for, and is cut")
                  'review 'feature 'normal "ada"
                  '("documents" "platform" "performance" "core")
                  '(2027 1 3) '())
            (task 105 "set-window-title-and-everything-else-of-it! breaks"
                  'todo 'bug 'high #f '("a-very-long-tag-that-is-cut" "core")
                  '(2026 12 25) (checks 0 12))
            (task 6 "Waits" 'done 'chore 'normal #f '() '(2026 12 1) '()))
           '(200 180 150 220 160 200)
           '(() (selected blocked) (hover) (floating) (blocked) ()))
          (let* ([waiting
                  (lambda (id title status kind priority who due waits)
                    ((eval 'make-task) id title "" status kind priority who
                                       '("ui" "core") due '() waits 0
                                       (+ 1798103100 (* 100000 id))))]
                 [ts (list
                      (waiting 1 "Plan" 'todo 'chore 'low #f #f '(4 2))
                      (waiting 2 "build a house" 'todo 'bug 'high "Bo"
                               '(2026 12 30) '(5))
                      (waiting 3 "Paint" 'doing 'feature 'urgent "ada"
                               '(2026 12 1) '(2 4))
                      (waiting 4 "Buy bricks of many colors and sizes" 'review
                               'chore 'normal "Claude" '(2026 12 24) '())
                      (waiting 5 "Dig" 'done 'chore 'high "bo" #f '()))])
            ;; which task is under which
            (call-with-values (lambda () ((eval 'tasks-forest) ts))
              (lambda (roots homes order)
                (apply say "roots" roots)
                (for-each (lambda (id)
                            (say "home" id (or (hashtable-ref homes id #f) 0)))
                          order)))
            (for-each
             (lambda (key)
               (for-each
                (lambda (dir)
                  (apply say "sorted" key dir
                         (map (eval 'task-id)
                              ((eval 'tasks-sorted) ts key dir))))
                '(up down)))
             '(id title status priority kind assignee due updated))
            (for-each
             (lambda (t flags)
               (for-each
                (lambda (key)
                  ((eval 'tasks-draw-cell) 10 20 160 29 flags t key
                                           '(2026 12 24)))
                '(id title status priority kind assignee due updated)))
             ts '(() (blocked) (hover dim) (selected dim) ()))
            (eval '(define (tasks-id-width) 60))
            (for-each
             (lambda (t w where flags)
               ((eval 'tasks-draw-node) 10 20 w 29 flags t where))
             ts '(300 300 260 300 180)
             '(#f "TASK-2" "TASK-3" "TASK-4" "TASK-5")
             '(() (blocked) () (dim) ()))))))
    (boids3d .
     ,(lambda ()
        (words-of-32!)
        (for-each take-library! '("demo/boids3d/shaders.sls"
                                  "demo/boids3d/rules.sls"
                                  "demo/boids3d/view.sls"))
        (let ([n 120] [across 20] [down 14] [w 320] [h 224])
          (define flock (make-flvector (* n 8) 0.0))
          (define shapes (make-flvector (* n 24) 0.0))
          (define tiles (make-fxvector (* across down 49) 0))
          (define (say-all name v m)
            (upto m (lambda (i)
                      (printf "~a ~a ~a\n" name i
                              (n2 (* 1000.0 (flvector-ref v i)))))))
          (define (step! rules dt)
            (let ([next (make-flvector (* n 8) 0.0)])
              (upto n (lambda (i)
                        (apply boids3d-steer i 0 flock next n
                               (append (boids3d-steering rules)
                                       (list boids3d-space dt)))))
              (set! flock next)))
          ;; Everything the field shows of the flock, in every seventh pixel.
          (define (look! yaw pitch distance left)
            (upto n (lambda (i)
                      (apply boids3d-place i 0 flock shapes
                             (append (boids3d-camera yaw pitch distance)
                                     (list (* h 1.07) (/ w 2.0) (/ h 2.0)
                                           boids3d-span boids3d-haze)))))
            (say-all "shape" shapes (* n 24))
            (fxvector-fill! tiles 0)
            (upto down
              (lambda (j)
                (upto across
                  (lambda (i)
                    (boids3d-bin i j shapes tiles n across 48 16.0)))))
            (upto (* across down)
              (lambda (i)
                (printf "tile ~a ~a ~a\n" i (fxvector-ref tiles (* i 49))
                        (fxvector-ref tiles (+ 1 (* i 49))))))
            (upto (quotient h 7)
              (lambda (j)
                (upto (quotient w 7)
                  (lambda (i)
                    (pixel (boids3d-view (* i 7) (* j 7) shapes tiles across
                                         48 16 h #xff22385f #xff6f88aa
                                         #xffe7bb93 #xff17161d left
                                         (/ 1.0 (* h 1.07)) 3.7 12.5
                                         (boids3d-horizon pitch))))))))
          (upto (* n 8)
            (lambda (i)
              (flvector-set! flock i
                (let ([r (random 1.0)])
                  (case (quotient (mod i 8) 3)
                    [(0) (* 260.0 (- r 0.5))]
                    [(1) (* 4.0 (- r 0.5))]
                    [else (if (= (mod i 8) 6) (* 6.0 r) 0.0)])))))
          (upto 12 (lambda (i)
                     (step! boids3d-default-rules (if (odd? i) 1.0 1.6))))
          (say-all "bird" flock (* n 8))
          (look! 0.6 -0.17 420.0 0.7)
          (upto 12
            (lambda (i)
              (step! '(cohesion 0.01 cohesion-radius 90.0 alignment 0.1
                       alignment-radius 60.0 separation 0.2
                       separation-radius 30.0 view-angle 360.0
                       clear-view 0.1 back-off 0.05 blocker-radius 50.0
                       blocker-cone 60.0 home 0.02 min-speed 1.0
                       max-speed 6.0)
                     1.0)))
          (say-all "bird" flock (* n 8))
          (look! 2.9 0.5 260.0 5.9))))
    (rules .
     ,(lambda ()
        (take-library! "demo/boids3d/rules.sls")
        (let ()
          (define (say rules)
            (let loop ([r rules])
              (unless (null? r)
                (printf "~a ~a\n" (car r) (n2 (* 100.0 (cadr r))))
                (loop (cddr r)))))
          (upto 5 (lambda (i) (say (boids3d-random-rules))))
          (for-each (lambda (key v)
                      (say (boids3d-set-rule boids3d-default-rules key v)))
                    '(min-speed max-speed min-speed cohesion)
                    '(4.5 0.75 2.0 0.15)))))
    (springies .
     ,(lambda ()
        (take-library! "demo/springies.sls")
        (for-each
         (lambda (name)
           (let* ([m (springies-build name 760.0 520.0)]
                  [springs (springies-model-springs m)])
             (for-each (lambda (s) (say "spring" (spring-a s) (spring-b s)
                                        (spring-stiffness s)
                                        (spring-damping s)
                                        (spring-rest-length s)))
                       springs)
             (let loop ([ps (springies-model-particles m)] [n 0])
               (when (= 0 (mod n 20))
                 (vector-for-each
                  (lambda (p) (say "at" (pt-x (particle-position p))
                                   (pt-y (particle-position p))
                                   (pt-x (particle-velocity p))
                                   (pt-y (particle-velocity p))))
                  ps))
               (let ([t (springies-pointer-tether 3 (make-pt 300.0 400.0))])
                 (if (= n 100)
                     (begin
                       (say "nearest"
                            (or (springies-nearest ps (make-pt 300.0 200.0)
                                                   500.0)
                                -1)
                            (or (springies-nearest ps (make-pt -900.0 0.0)
                                                   50.0)
                                -1))
                       (draw-springies ps springs t 520.0)
                       (printf "~a\n" (springies-status-text name ps springs
                                                            #f 1.25 #t)))
                     (loop (springies-frame ps (if (< 40 n 60) (cons t springs)
                                                   springs)
                                            (springies-model-settings m)
                                            760.0 520.0)
                           (+ n 1)))))))
         '(ball tire))))
    (boids .
     ,(lambda ()
        (take-library! "demo/boids.sls")
        (let ([w 400.0] [h 300.0])
          (let run ([rules boids-default-rules] [again? #t])
            (seed! 77)
            (let loop ([f (boids-scatter 60 w h)] [n 0])
              (when (= 0 (mod n 10))
                (upto 60 (lambda (i) (say (boid-x f i) (boid-y f i)
                                          (boid-vx f i) (boid-vy f i)))))
              (if (= n 60)
                  (begin
                    (upto 60 (lambda (i) (draw-boid f i)))
                    (say (boids-size (boids-resize f 20 w h)))
                    (printf "~a\n" (boids-status-text 60 0.35 #t)))
                  (let ([next (make-flvector 240)])
                    (boids-steer! 0 60 f next (boids-steering rules))
                    (boids-keep-on-screen! next
                                           (boids-rule rules 'min-speed)
                                           (boids-rule rules 'max-speed) w h)
                    (loop next (+ n 1)))))
            (when again?
              (run '(cohesion 0.03 cohesion-radius 80.0 alignment 0.2
                     alignment-radius 60.0 separation 0.05
                     separation-radius 12.0 view-angle 270.0 clear-view 0.1
                     back-off 0.08 blocker-radius 40.0 blocker-cone 90.0
                     min-speed 1.0 max-speed 4.0)
                   #f))))))
    (life .
     ,(lambda ()
        (take-library! "demo/life.sls")
        (let* ([cols 37] [rows 23] [n (* cols rows)] [g (make-bytevector n 0)]
               [next (make-bytevector n 0)] [pix (make-bytevector (* 4 n) 0)]
               [colors (make-fxvector rows)] [seeds (make-fxvector rows)])
          (upto rows (lambda (y)
                       (fxvector-set! colors y (+ #xff000000 (* 1000 y)))
                       (fxvector-set! seeds y (* 1234567 (+ y 1)))))
          (life-seed-rows! 0 rows g seeds cols)
          (let loop ([g g] [next next] [k 0])
            (upto rows
              (lambda (y)
                (upto cols (lambda (x)
                             (printf "~a" (bytevector-u8-ref
                                           g (+ x (* y cols))))))
                (newline)))
            (unless (= k 12)
              (life-step-rows! 0 11 pix g next colors #xff000001 cols rows)
              (life-step-rows! 11 rows pix g next colors #xff000001 cols rows)
              (loop next g (+ k 1))))
          (upto n (lambda (i)
                    (pixel (bytevector-u32-native-ref pix (* 4 i)))))
          (life-paint-rows! 0 rows pix g colors #xff000002 cols)
          (upto n (lambda (i)
                    (pixel (bytevector-u32-native-ref pix (* 4 i))))))
        (for-each (lambda (v) (say (life-amount v)))
                  '(12.0 1234.0 5678901.0 2.5e9))
        (for-each (lambda (c) (say (life-chunk-rows c) (life-nearest-stop c)))
                  '(1 7 11 80 9000))
        (printf "~a\n" (life-status-text 12 #t 72 44 12.5))))
    (fireflies .
     ,(lambda ()
        (take-library! "games/fireflies.sls")
        (let ([g (fireflies-new 640.0 480.0 1)])
          (upto 1500
            (lambda (i)
              (let ([b (fireflies-nearest-lit g)])
                (when (and b (< i 1100))
                  (fireflies-head! g (fireflies-bug-x b) (fireflies-bug-y b)))
                (when (> i 1100) (fireflies-key! g 'left)))
              (fireflies-step! g (/ 1.0 60))
              (when (= 0 (mod i 100))
                (say i (fireflies-state-score g) (fireflies-state-lives g)
                     (fireflies-state-level g) (fireflies-state-x g)
                     (fireflies-state-y g) (length (fireflies-state-bugs g)))
                (fireflies-draw-field g 640.0 480.0))))
          (fireflies-click! g 10.0 10.0)
          (fireflies-key! g 'return)
          (fireflies-resize! g 300.0 260.0)
          (fireflies-draw-field g 300.0 260.0))))
    (clock .
     ,(lambda ()
        (eval '(define (date-hour d) (car d)))
        (eval '(define (date-minute d) (cadr d)))
        (eval '(define (date-second d) (caddr d)))
        (take-library! "schevana/apps/clock.sls")
        (draw-clock-face '(10 24 16) 230.0 260.0)
        (draw-clock-face '(0 0 0) 230.0 260.0)
        (draw-clock-face '(23 59 59) 500.0 140.0)))
    (complete .
     ,(lambda ()
        (eval '(import (only (schevana base) filter-map string-prefix?)))
        (eval '(define-syntax define-made
                 (syntax-rules () [(_ n v) (define n v)])))
        (take-library! "schevana/kits/complete.sls")
        (eval '(define *complete-sources*
                 (make-hashtable string-hash string=?)))
        (let ([names '("text-draw-centered" "window-content-size"
                       "head:split-window" "head:window-split"
                       "*scratch*" "set-window-title!"
                       "move-window!" "resize-window!"
                       "window-title" "window-box"
                       "windows" "set-theme!"
                       "set-palette!" "theme"
                       "tile-windows!" "toggle-maximize!"
                       "Text-Width" "text-widest"
                       "string->number" "number->string"
                       "list->string" "call-with-values"
                       "with-translation" "make-gpu-buffer"
                       "a-b-a-b" "aa-a-b"
                       "x" "car"
                       "cadr" "cdr"
                       "cons" "cons*"
                       "caddr" "vector-ref"
                       "vector-set!" "define-window-style"
                       "wcs-of" "cs-w-s")])
          (for-each
           (lambda (q)
             (let ([ranked (vector->list
                            (complete-rank q (map (lambda (n) (cons n 'name))
                                                  names)
                                           (lambda (n) #f)))])
               (printf "~a:~{ ~a~}\n" q (map car ranked))
               (printf "shared ~a\n"
                       (complete-shared q (list->vector ranked)))))
           '("tdc" "wcs" ":sp" "*" "st" "sw"
             "swt" "w!" "t" "te" "win" "str>n"
             "n>s" "ab" "aab" "c" "cd" "vs"
             "mw!" "TW" "x" "zz" "-w" "a-b"
             "split" "tm" "rw")))))
    (syntax .
     ,(lambda ()
        (for-each
         (lambda (x)
           (when (and (pair? x) (eq? (car x) 'define)
                      (memq (if (pair? (cadr x)) (caadr x) (cadr x))
                            '(transcript-draw-scheme transcript-keywords)))
             (eval x)))
         (library-forms "schevana/kits/transcript.sls"))
        (for-each
         (lambda (x)
           (when (and (pair? x) (eq? (car x) 'define) (pair? (cadr x))
                      (memq (caadr x) '(scan-parens matching-paren line-end)))
             (eval x)))
         (library-forms "schevana/apps/repl.sls"))
        ;; each line's colors, a stretch at a time, from its start and from 3
        (for-each
         (lambda (s)
           (for-each
            (lambda (from)
              (let ([v ((eval 'transcript-draw-scheme) s from)])
                (let loop ([i 1] [start 0])
                  (when (<= i (vector-length v))
                    (if (or (= i (vector-length v))
                            (not (eq? (vector-ref v i) (vector-ref v start))))
                        (begin
                          (printf "~a-~a ~a " start i
                                  (if (eq? (vector-ref v start) 'repl-paren)
                                      'text-faint
                                      (vector-ref v start)))
                          (loop (+ i 1) i))
                        (loop (+ i 1) start))))
                (newline)))
            '(0 3))
           ;; and the pair of parentheses to mark, with the cursor at each place
           (do ([p 0 (+ p 1)]) ((> p (string-length s)))
             (let ([pair (or (and (> p 0)
                                  (memv (string-ref s (- p 1)) '(#\) #\]))
                                  (let ([m ((eval 'matching-paren) s (- p 1))])
                                    (and m (list m (- p 1)))))
                             (and (< p (string-length s))
                                  (memv (string-ref s p) '(#\( #\[))
                                  (let ([m ((eval 'matching-paren) s p)])
                                    (and m (list p m)))))])
               (if pair (printf "~a:~a-~a " p (car pair) (cadr pair)) (void))))
           (newline))
         '("(define (fib n) (if (< n 2) n (+ (fib (- n 1)) (fib (- n 2)))))"
           "(map (lambda (x) (* x 2.5)) '(1 -2 3e4 .5 1/2 #xff +)) ; doubled"
           "(display \"a \\\"quoted\\\" word\") (newline)"
           "`(a ,b ,@c) #t #f #\\a #\\space [let* ([x 1]) x]"
           "(set-theme! 'accent #xff9e64) \"open"
           "plain words 12 abc-1 1+ - ... (cond [else 1e x1 1.2.3 #b101 #b102])"
           "   (when (and #true (or)) (guard (e [#t e]) (raise 1)))"))))
    (files .
     ,(lambda ()
        (eval '(import (only (schevana base) string-prefix? string-suffix?
                             string-split string-contains-ci? list-index)))
        (eval '(define ui-month-names
                 '#("Jan" "Feb" "Mar" "Apr" "May" "Jun" "Jul" "Aug" "Sep"
                    "Oct" "Nov" "Dec")))
        (eval '(define (ui-forget! . any) #f))
        ;; the disk's own order, where two are the same, is no one's to match
        (eval `(define (directory-list f)
                 (sort string-ci<? (',directory-list f))))
        (take-library! "schevana/desktop/file-dialog.sls")
        ;; what a pick closes and calls is the window's; here it is said
        (eval '(define (file-dialog-pick! d p) (printf "picked ~a\n" p)))
        (let ([root (string-append (getenv "PORT") "/tests/files")])
          (define (browse picks)
            ((eval 'make-file-dialog) #f #f #f
             '(("Scheme files" "ss" "sls" "scm") ("All files")) picks #f root
             '() '() #f "" "" 0 #f '(name . up) #f (cons #f '()) #f))
          (define (look d)
            (printf "at ~a:~{ ~a~}\n" ((eval 'file-dialog-folder) d)
                    (map (eval 'file-dialog-entry-name)
                         ((eval 'file-dialog-shown) d))))
          (define (choose! d name)
            (let ([e (find (lambda (e)
                             (equal? ((eval 'file-dialog-entry-name) e) name))
                           ((eval 'file-dialog-entries) d))])
              ((eval 'file-dialog-selected-set!) d e)
              ((eval 'file-dialog-name-set!)
               d (if ((eval 'file-dialog-entry-dir? ) e) "" name))))
          (for-each
           (lambda (p)
             (printf "~a -> ~a; above ~a; in home ~a; not ~a\n" p
                     ((eval 'file-dialog-clean) p)
                     ((eval 'file-dialog-above) ((eval 'file-dialog-clean) p))
                     (map car ((eval 'file-dialog-crumbs)
                               ((eval 'file-dialog-clean) p) "/home/me"))
                     (map cdr ((eval 'file-dialog-crumbs)
                               ((eval 'file-dialog-clean) p) "/"))))
           '("/" "/a" "/a/b/" "//a//b" "/a/./b/../c" "/../x" "/home/me"
             "/home/me/code/x" "/home/meg/x" "/a/b/../../.."))
          (putenv "HOME" "/home/me")
          (for-each
           (lambda (folder text)
             (printf "~a in ~a: ~a\n" text folder
                     ((eval 'file-dialog-resolve) folder text)))
           '("/lab" "/lab" "/lab" "/lab" "/lab" "/lab/x" "/lab" "/")
           '("~" "~/x/../y" "/etc/" "a/b" "../up" "../.." "~a" "z"))
          (for-each
           (lambda (n)
             (printf "~a: ~a\n" n ((eval 'file-dialog-size-label) n)))
           '(0 1 999 1000 1049 1050 1250 9949 9950 999949 999950 1000000
             4200000 1234567890 5000000000000 12345678901234567))
          (for-each
           (lambda (secs)
             (printf "~a: ~a\n" secs
                     ((eval 'file-dialog-date-label) secs 1700005000)))
           '(1700000000 1700005000 1699950000 1699000000 1672531199 1672531200
             1709164800 951782400 0))
          (let ([d (browse 'files)])
            (look d)
            (for-each
             (lambda (key dir)
               ((eval 'file-dialog-sort-set!) d (cons key dir)) (look d))
             '(name size size name) '(down up down up))
            ((eval 'file-dialog-type-set!) d 1) (look d)
            ((eval 'file-dialog-hidden?-set!) d #t) (look d)
            ((eval 'file-dialog-filter-set!) d "A") (look d)
            ((eval 'file-dialog-hidden?-set!) d #f)
            ((eval 'file-dialog-filter-set!) d "")
            ((eval 'file-dialog-open!) d)
            (choose! d "alpha") ((eval 'file-dialog-open!) d) (look d)
            (choose! d "deep") ((eval 'file-dialog-open!) d) (look d)
            ((eval 'file-dialog-back!) d) (look d)
            ((eval 'file-dialog-back!) d) (look d)
            ((eval 'file-dialog-back!) d) (look d)
            ((eval 'file-dialog-forward!) d) (look d)
            ((eval 'file-dialog-up!) d) (look d)
            ((eval 'file-dialog-forward!) d) (look d)
            (choose! d "apple.ss") ((eval 'file-dialog-open!) d)
            ((eval 'file-dialog-name-set!) d "none.ss")
            ((eval 'file-dialog-open!) d)
            ((eval 'file-dialog-name-set!) d "alpha/../Beta/b.scm")
            ((eval 'file-dialog-open!) d)
            (for-each
             (lambda (t)
               (printf "~s:~{ ~a~}\n" t ((eval 'file-dialog-choices) d t)))
             '("" "a" "al" "alpha/" "alpha/d" "B" "nowhere/" "." "../files/z"))
            ((eval 'file-dialog-type-set!) d 0)
            (printf "~{ ~a~}\n" ((eval 'file-dialog-choices) d "")))
          (for-each
           (lambda (picks)
             (let ([d (browse picks)])
               (printf "~a:" picks)
               (for-each
                (lambda (name)
                  ((eval 'file-dialog-name-set!) d name)
                  (printf " ~a" (or ((eval 'file-dialog-choice) d) "none")))
                '("" "alpha" "zed" "nothing"))
               (newline)))
           '(files folders any)))))
    (viewer .
     ,(lambda ()
        ;; the viewer's sums alone: a view is a vector of what they ask of it
        (eval '(define *canvas-pw* 1.0))
        (eval '(define *canvas-ph* 1.0))
        (eval '(define draw-scale (lambda () 1)))
        (eval '(define (pipeline-kept-box v) #f))
        (eval '(define (pipeline-view-zoom v) (vector-ref v 0)))
        (eval '(define (pipeline-view-center v) (vector-ref v 1)))
        (eval '(define (pipeline-view-zoom-set! v z) (vector-set! v 0 z)))
        (eval '(define (pipeline-view-center-set! v c) (vector-set! v 1 c)))
        (for-each
         (lambda (x)
           (when (and (pair? x) (eq? (car x) 'define)
                      (memq (if (pair? (cadr x)) (caadr x) (cadr x))
                            '(pipeline-zoom-most pipeline-zoom-step
                              pipeline-viewer-box pipeline-viewer-fit
                              pipeline-viewer-zoom pipeline-viewer-center
                              pipeline-viewer-origin pipeline-viewer-pixel
                              pipeline-zoom-at!)))
             (eval x)))
         (library-forms "schevana/apps/pipeline.sls"))
        (for-each
         (lambda (screen size)
           (eval `(set! *canvas-pw* ,(car screen)))
           (eval `(set! *canvas-ph* ,(cdr screen)))
           (let ([v (vector #f #f)] [w (car size)] [h (cdr size)])
             (define (tell)
               (let-values ([(x y k) ((eval 'pipeline-viewer-origin)
                                      v 0 0 w h)])
                 (let ([p ((eval 'pipeline-viewer-pixel)
                           v 0 0 w h 100.0 70.0)])
                   (say "view" x y k (car p) (cdr p)))))
             (tell)
             (for-each
              (lambda (z)
                ((eval 'pipeline-zoom-at!) v 0 0 w h (car z) (cadr z)
                                           (caddr z))
                (tell))
              '((100.0 70.0 1.0) (100.0 70.0 3.0) (300.0 20.0 2.0)
                (10.0 200.0 -1.0) (0.0 0.0 9.0) (200.0 200.0 40.0)
                (50.0 60.0 -12.0) (50.0 60.0 -40.0) (150.0 60.0 2.5)))
             (vector-set! v 0 1)
             (vector-set! v 1 '(300.0 . 200.0))
             (tell)
             (vector-set! v 1 '(-50.0 . 20000.0))
             (tell)))
         '((1200.0 . 800.0) (1600.0 . 950.0) (100.0 . 80.0) (333.0 . 777.0))
         '((420.0 . 300.0) (928.0 . 601.0) (420.0 . 300.0) (211.0 . 95.0)))))
    (schaeme .
     ,(lambda ()
        ;; a line's form, and what it gives, or that it fails; by itself each
        (for-each
         (lambda (file)
           (call-with-input-file
            (string-append (getenv "PORT") "/lib/schaeme/forms/" file)
            (lambda (p)
              (let loop ()
                (let ([line (get-line p)])
                  (unless (eof-object? line)
                    (unless (or (string=? line "")
                                (char=? (string-ref line 0) #\;))
                      (printf "~a\n  ~a\n" line
                              (guard (c [#t "an error"])
                                (let ([v (eval (read (open-input-string line))
                                               (copy-environment
                                                (scheme-environment) #t))])
                                  (if (eq? v (void)) "" (format "~s" v))))))
                    (loop)))))))
         (sort string<? (directory-list
                         (string-append (getenv "PORT")
                                        "/lib/schaeme/forms"))))))
    (floats .
     ,(lambda ()
        ;; numbers that only +, -, * and / make, which are the same bits
        ;; wherever they are done
        (do ([i 1 (+ i 1)]) ((> i 400))
          (let ([x (fixnum->flonum i)])
            (for-each (lambda (v) (write v) (newline))
                      (list (/ x 7.0) (* x 0.1) (/ 1.0 (+ (* x x) 1.0))
                            (/ (* x 1e15) 3.0) (/ x 1e9) (* x x x 1234.5)
                            (- 0.0 (/ x 3e-5)) (* x 1e19)
                            (/ 1.0 (* x 1e21))))))))
    (lispm .
     ,(lambda ()
        (eval '(import (only (schevana base) clamp)))
        (for-each
         (lambda (x)
           (when (and (pair? x) (eq? (car x) 'define) (pair? (cadr x))
                      (memq (caadr x) '(ui-scrollbar-end ui-scrollbar-part
                                        ui-lispm-scroll-offset)))
             (eval x)))
         (library-forms "schevana/kits/ui.sls"))
        ;; a bar from 10 on, 200 long, with Genera's end boxes of 12 and a
        ;; track between them; and one with no end boxes, as the CADR's
        (for-each
         (lambda (areas track)
           (for-each
            (lambda (view)
              (for-each
               (lambda (off)
                 (for-each
                  (lambda (p)
                    (for-each
                     (lambda (press)
                       (printf "~a ~a ~a ~a ~a ~a: ~a\n" (length areas) view
                               off p (car press) (cdr press)
                               ((eval 'ui-lispm-scroll-offset)
                                areas #f 10 200 (car track) (cdr track) p off
                                900 view 14 (car press) (cdr press))))
                     '((left . #f) (left . #t) (middle . #f) (right . #f)
                       (right . #t) (other . #f))))
                  '(0 10 15 21 22 60 109 110 111 197 198 209 210 400)))
               '(0 14 300 700 760)))
            '(140 147 13)))
         '(((thumb 0 40 18 50) (track 0 22 18 176) (up 0 10 18 12)
            (down 0 198 18 12))
           ((thumb 0 40 3 50) (track 0 10 3 200)))
         '((22 . 176) (10 . 200)))))
    (palettes .
     ,(lambda ()
        (for-each
         (lambda (p)
           (core-set-palette! p)
           (for-each (lambda (k)
                       (let ([c (core-theme k)])
                         (say p k (if (fixnum? c) c
                                      (let-values ([(r g b a)
                                                    (core-color-rgba c)])
                                        (ink-text c))))))
                     '(bg-0 bg-1 bg-2 bg-3 text text-dim text-faint accent
                       accent-2 red orange yellow green cyan teal magenta
                       desktop-top desktop-bottom watermark panel selection
                       panel-text panel-dim panel-hover window-bg
                       window-border window-border-focus title-bg
                       title-bg-focus title-text title-text-dim button-close
                       button-min button-max button-idle)))
         palette-names)))))

;; A pixel's three channels: a paint's own rounding may go either way by one.
(define (pixel c)
  (say "px" (fxand 255 (fxarithmetic-shift-right (exact c) 16))
       (fxand 255 (fxarithmetic-shift-right (exact c) 8))
       (fxand 255 (exact c))))

(define core-set-palette! (eval 'set-palette!))
(define core-theme (eval 'theme))
(eval '(set-style! 'spine))

(let ([s (assq (string->symbol (cadr (command-line))) scenarios)])
  (unless s (format (current-error-port) "no scenario ~a\n"
                    (cadr (command-line)))
    (exit 2))
  ((cdr s)))
