;;; tools/aether/ports.ss — what tools/aether.ss makes of Schevana's
;;; libraries: each port's name, which is its module's under
;;; ports/aether/lib, and what it takes.
;;;
;;;   (from path ...)           the libraries read
;;;   (roots (name type ...))   the procedures to start from, with the types
;;;                             their arguments come with
;;;   (values name ...)        the values wanted besides those they reach
;;;   (strip "prefix-" ...)     what is dropped from the front of its names
;;;   (as (name there) ...)     a name that is another in Aether
;;;   (inline (name) ...)       a procedure written out where it is called:
;;;                             it is given a procedure, or lists of any type
;;;   (clause (name n) ...)     which clause of a case-lambda
;;;   (types (proc var type))   a type the uses don't give
;;;   (fields (record type ...))
;;;   (extern (name (type ...) plain type there) ...)
;;;                             a name another module provides
;;;   (imports module ...)  (says line ...)

;; The core's drawing, which ports/aether/lib/sch_draw provides.
(drawing!
 '(fill-box (float float float float ink float) plain void)
 '(stroke-box (float float float float ink float float) plain void)
 '(fill-circle (float float float ink) plain void)
 '(stroke-circle (float float float ink float) plain void)
 '(draw-line (float float float float ink float) plain void)
 '(draw-polyline ((slice pt) ink float) plain void)
 '(fill-polygon ((slice pt) ink) plain void)
 '(draw-text (float float string ink font) plain void)
 '(text-draw-centered (float float float float string ink font) plain void)
 '(text-width (string font) plain float)
 '(font-line-height (font) plain float)
 '(font (string int symbol) plain font "font_of")
 '(alpha (ink float) plain ink "faint")
 '(mix (ink ink float) plain ink "blend")
 '(fill-glow (float float float ink) plain void)
 '(linear-gradient (float float float float ink ...) stops ink 4
                   "linear_gradient")
 '(radial-gradient (float float float ink ...) stops ink 3
                   "radial_gradient"))

(port! 'prism_relay
  '(from "games/prism-relay/board.sls" "games/prism-relay/solver.sls"
         "games/prism-relay/generator.sls" "games/prism-relay/glass.sls")
  '(says "Prism Relay's bench, its solver, the chambers made from their"
         "numbers, and the paint of the glass.")
  '(strip "prism-")
  '(as (prism-trace! "trace_into"))
  '(values prism-most-cells prism-splitters-from)
  '(inline (prism-pick))
  '(imports sch_core)
  '(roots (prism-generate int)
          (prism-trace text int)
          (prism-tally text (slice int))
          (prism-solved? text (slice int))
          (prism-turned char)
          (prism-turnable? char)
          (prism-cell-lit? int)
          (prism-ring-at text)
          (prism-next-optic text int int)
          (prism-optic-toward text int int int)
          (prism-swing-ease float)
          (prism-glass)))

(port! 'springies
  '(from "demo/springies.sls")
  '(says "Springies' physics and its models: masses, springs, and the"
         "Runge-Kutta step."
         ""
         "Ported to Scheme from Springies in Agave"
         "(github.com/dharmatech/agave), which followed Douglas DeCarlo's"
         "XSpringies (1991).")
  '(strip "springies-")
  '(inline (springies-rk4))
  '(merge (spring tether))
  '(values springies-step-ms)
  '(as (draw-springies "draw") (pt "Vec"))
  '(extern (springies-setting (plist symbol) keyed
             ((gravity? bool) (steps int)) "plist_ref"))
  '(imports sch_core sch_draw)
  '(roots (springies-frame (slice particle) (slice spring) plist float float)
          (springies-build symbol float float)
          (springies-kick (slice particle))
          (springies-nearest (slice particle) pt float)
          (springies-pointer-tether int pt)
          (draw-springies (slice particle) (slice spring) (opt tether) float)
          (springies-status-text symbol (slice particle) (slice spring) bool
                                 float bool)))

(port! 'boids
  '(from "demo/boids.sls")
  '(says "Boids, Craig Reynolds' flocking simulation (1987): the rules, the"
         "step and the screen's edges."
         ""
         "Ported to Scheme from Boids in Niva"
         "(github.com/dharmatech/boids-niva).")
  '(strip "boids-")
  '(values boids-default-rules boids-step-ms boids-count boids-max-count)
  '(extern (boids-rule (plist symbol) keyed () "plist_ref")
           (crew-for* () plain void))
  '(imports sch_core sch_draw)
  '(roots (boids-steer! int int (slice float) (slice float) (slice float))
          (boids-steering plist)
          (boids-chunk int)
          (boids-keep-on-screen! (slice float) float float float float)
          (boids-scatter int float float)
          (boids-resize (slice float) int float float)
          (boids-size (slice float))
          (draw-boid (slice float) int)
          (boids-status-text int float bool)))

(port! 'life
  '(from "demo/life.sls")
  '(says "Conway's Game of Life: a generation, its seeding and its paint,"
         "each on rows of its own, so that threads can share them.")
  '(strip "life-")
  '(imports sch_core sch_draw)
  '(types (life-seed-rows! s long))
  '(roots (life-step-rows! int int (slice byte) (slice byte) (slice byte)
                           (slice int) int int int)
          (life-seed-rows! int int (slice byte) (slice long) int)
          (life-paint-rows! int int (slice byte) (slice byte) (slice int) int
                            int)
          (life-chunk-rows int)
          (life-nearest-stop int)
          (life-amount float)
          (life-ms float)
          (life-status-text int bool int int float)))

(port! 'boids3d
  '(from "demo/boids3d/shaders.sls" "demo/boids3d/rules.sls"
         "demo/boids3d/view.sls")
  '(says "Boids 3D's shaders: a step of the flock, each bird's place on the"
         "screen, the birds each tile lists, and the evening they fly in.")
  '(strip "boids3d-")
  '(values boids3d-default-rules boids3d-span boids3d-haze boids3d-words
           boids3d-shape-words boids3d-tile boids3d-tile-most boids3d-space)
  '(extern (boids3d-rule (plist symbol) keyed () "plist_ref"))
  '(imports sch_core)
  '(roots (boids3d-steer) (boids3d-place) (boids3d-bin) (boids3d-view)
          (boids3d-steering plist)
          (boids3d-camera float float float)
          (boids3d-horizon float)))

(port! 'rings
  '(from "demo/rings.sls")
  '(says "Rings: six paints of the shader language. A paint is a function of"
         "a pixel here, as it is in Schevana's twin, its software GPU.")
  '(strip "rings-")
  '(as (rgb "pixel_of") (byte "byte_of"))
  '(imports sch_core)
  '(roots (rings-ripples) (rings-plasma) (rings-julia) (rings-metaballs)
          (rings-cells) (rings-fire)))

(port! 'fireflies
  '(from "games/fireflies.sls")
  '(says "Fireflies: a glass jar catches the fireflies that are lit, and a"
         "moth cracks it. The whole game, its rules and its drawing.")
  '(strip "fireflies-")
  '(as (fireflies-new "start"))
  '(imports sch_core sch_draw)
  '(types (fireflies-random! s long))
  '(fields (fireflies-state float float long float float float float #f int
                            int int float float float #f (opt long) #f font
                            font))
  '(roots (fireflies-new float float long)
          (fireflies-frame! fireflies-state long)
          (fireflies-step! fireflies-state float)
          (fireflies-resize! fireflies-state float float)
          (fireflies-head! fireflies-state float float)
          (fireflies-click! fireflies-state float float)
          (fireflies-key! fireflies-state symbol)
          (fireflies-nearest-lit fireflies-state)
          (fireflies-draw-field fireflies-state float float)))

(port! 'clock_face
  '(from "schevana/apps/clock.sls")
  '(says "The Clock's face, for a time of day.")
  '(as (draw-clock-face "draw"))
  '(clause (draw-clock-face 1))
  '(extern (date-hour (Moment) plain int "hour_of")
           (date-minute (Moment) plain int "minute_of")
           (date-second (Moment) plain int "second_of"))
  '(imports sch_core sch_draw)
  '(roots (draw-clock-face Moment float float)))

(port! 'sch_icons
  '(from "schevana/apps/clock.sls" "schevana/apps/repl.sls"
         "schevana/apps/tasks.sls" "schevana/apps/settings.sls"
         "schevana/apps/monitor.sls" "schevana/apps/pipeline.sls"
         "schevana/apps/envs.sls" "schevana/apps/debug-repl.sls"
         "demo/boids.sls" "demo/boids3d.sls" "demo/life.sls"
         "demo/rings.sls" "demo/sketch.sls" "demo/springies.sls"
         "demo/widgets.sls" "games/fireflies.sls" "games/prism-relay.sls")
  '(says "The apps' icons, each drawn s wide with its corner at (x, y).")
  '(extern (ui-icon-ink ((slice symbol) ink) plain ink "icon_ink"))
  '(imports sch_core sch_draw)
  (cons 'roots
        (map (lambda (name) (list name 'float 'float 'float '(slice symbol)))
             '(clock-draw-icon
               repl-draw-icon
               tasks-draw-icon
               settings-draw-icon
               monitor-draw-icon
               pipeline-draw-icon
               debug-repl-draw-icon
               boids-draw-icon
               boids3d-draw-icon
               life-draw-icon
               rings-draw-icon
               sketch-draw-icon
               springies-draw-icon
               widgets-draw-icon
               fireflies-draw-icon
               prism-draw-icon))))

;;; ------------------------------------------------------------------ data
;;; What a library registers as it loads is read out of its forms, and
;;; written as Aether's data.

;; Returns the forms like (op ...) anywhere in the libraries at paths.
(define (forms-of op paths)
  (let ([found '()])
    (define (look x)
      (when (pair? x)
        (if (and (eq? (car x) op) (list? x))
            (set! found (cons x found))
            (begin (look (car x)) (look (cdr x))))))
    (for-each (lambda (path)
                (for-each (lambda (d) (look (cdr d))) (read-library path)))
              paths)
    (reverse found)))

(define (files-in folder)
  (map (lambda (f) (string-append folder "/" f))
       (filter (lambda (f) (string-suffix? ".sls" f))
               (sort string<? (directory-list (at-root folder))))))

(define (data-header from . says)
  (append
   (list "// Generated by tools/aether.ss: do not edit. Change the translator,"
         "// or what it takes (tools/aether/ports.ss), and run"
         "//   scheme --script tools/aether.ss --all"
         (format "// From ~a." from) "//")
   (map (lambda (s) (string-append "// " s)) says)))

(define (made-value path name)   ; the (define name value) in path
  (let ([d (find (lambda (d)
                   (let ([x (cdr d)])
                     (and (pair? x)
                          (memq (car x) '(define define-made define-state))
                          (eq? (cadr x) name))))
                 (read-library path))])
    (caddr (cdr d))))

(define (pairs-of plist)
  (if (null? plist) '()
      (cons (cons (car plist) (cadr plist)) (pairs-of (cddr plist)))))

;; The palettes: the built-in colors, each palette's own over them, and how
;; every other color is made of those.
(data-port! 'sch_palettes
  (lambda ()
    (define theme-file "schevana/core/theme.sls")
    (define base (pairs-of (cadr (made-value theme-file 'base-colors))))
    ;; a pattern is the color it is from afar: its ink, as much of it as its
    ;; rows have, over the paper of the windows
    (define (solid c own)
      (define (color k) (let ([e (or (assq k own) (assq k base))]) (cdr e)))
      (define (part c by) (fxand 255 (fxsrl c by)))
      (cond
        [(fixnum? c) c]
        [(symbol? c) (color c)]
        [else
          (let* ([cells (string->list (apply string-append (cdddr c)))]
                 [t (/ (length (filter (lambda (x) (char=? x #\#)) cells))
                       (length cells))]
                 [ink (color (cadr c))] [paper (color 'bg-1)])
            (fold-left
             (lambda (n by)
               (+ (* 256 n)
                  (exact (round (+ (part paper by)
                                   (* t (- (part ink by)
                                           (part paper by))))))))
             0 '(16 8 0)))]))
    (define palettes
      (map (lambda (f)
             (list (symbol->string (cadr f)) (caddr f)
                   (if (null? (cdddr f)) '()
                       (pairs-of (cadr (cadddr f))))))
           (forms-of 'define-palette (files-in "schevana/palettes"))))
    ;; (list 'key (same 'from) 'key (theme-rule (mix 'a 'b t)) ...)
    (define rules
      (map (lambda (r)
             (let ([x (cdr r)] [key (cadr (car r))])
               (if (eq? (car x) 'same)
                   (list key (cadr (cadr x)) (cadr (cadr x)) 0.0)
                   (let ([m (cadr x)])
                     (list key (cadr (cadr m)) (cadr (caddr m))
                           (cadddr m))))))
           (pairs-of (cdr (caddr (made-value theme-file 'derived-colors))))))
    (define (arms xs value)
      (map (lambda (x) (format "        \"~a\" -> ~a" (car x) (value x))) xs))
    (define (function name) (string-append "colors_" (snake name)))
    (join-strings
     (append
      (data-header "schevana/palettes and schevana/core/theme.sls"
                   "The palettes: each is the colors it names, over the"
                   "built-in ones, Tokyo Night's. The rest of a look's colors"
                   "are made from those.")
      '("" "exports (Rule, palette_names, palette_title, palette_color,"
        "         color_rule, base_keys)" ""
        "// A color made from two others: t of the way from one to the next."
        "struct Rule { from: string, into: string, t: float }" ""
        "palette_names() -> string[] {" "    names = make([]string, 0)")
      (map (lambda (p) (format "    names.push(\"~a\")" (car p))) palettes)
      '("    return names" "}" "" "base_keys() -> string[] {"
        "    keys = make([]string, 0)")
      (map (lambda (b) (format "    keys.push(\"~a\")" (car b))) base)
      '("    return keys" "}" "" "palette_title(name: string) -> string {"
        "    return match name {")
      (arms palettes (lambda (p) (format "\"~a\"" (cadr p))))
      '("        _ -> name" "    }" "}" ""
        "// The color key has in the palette named, or -1 if it has none."
        "palette_color(palette: string, key: string) -> int {"
        "    own = match palette {")
      (arms palettes (lambda (p) (format "~a(key)" (function (car p)))))
      '("        _ -> -1" "    }"
        "    return if own >= 0 { own } else { colors_built_in(key) }" "}" "")
      (apply append
             (map (lambda (p)
                    (if (null? (caddr p))
                        (list (format "~a(key: string) -> int { return -1 }"
                                      (function (car p)))
                              "")
                        (append
                         (list (format "~a(key: string) -> int {"
                                       (function (car p)))
                               "    return match key {")
                         (arms (caddr p)
                               (lambda (c)
                                 (format "0x~a"
                                         (hex6 (solid (cdr c) (caddr p))))))
                         '("        _ -> -1" "    }" "}" ""))))
                  (cons (list "built-in" "" base) palettes)))
      '("// How the color key is made, when no palette gives it."
        "color_rule(key: string) -> Rule {" "    return match key {")
      (arms rules (lambda (r)
                    (format "Rule { from: \"~a\", into: \"~a\", t: ~a }"
                            (cadr r) (caddr r)
                            (number-text (cadddr r) 'float))))
      '("        _ -> Rule { from: \"\", into: \"\", t: 0.0 }" "    }" "}"))
     "\n")))

;; The demos' backlog: each add-task! is a task with what is said of it in
;; its block, then what waits for what and where each goes.
(data-port! 'sch_backlog
  (lambda ()
    (define forms
      (cdr (car (forms-of 'at-load-once '("demo/backlog.sls")))))
    (define (text s) (format "\"~a\"" (escape s)))
    (define (value v) (if (and (pair? v) (eq? (car v) 'quote)) (cadr v) v))
    (define (field key v)
      (define (say word x) (list (format "        ~a(~a)" word x)))
      (case key
        [(tags) (apply append (map (lambda (g) (say "tagged" (text g))) v))]
        [(checklist)
         (apply append
                (map (lambda (c)
                       (if (pair? c)
                           (say (if (cdr c) "checked" "check") (text (car c)))
                           (say "check" (text c))))
                     v))]
        [(due) (say "due_in" (cadr v))]
        ;; a description made from the tree's own files is left out
        [(description) (if (string? v) (say "about" (text v)) '())]
        [else (say key (text (format "~a" v)))]))
    (define (task x)
      (let ([fields (pairs-of (cddr x))])
        (if (null? fields)
            (list (format "    _t = new_task(b, ~a)" (text (cadr x))))
            (append
             (list (format "    task(b, ~a) {" (text (cadr x))))
             (apply append
                    (map (lambda (f)
                           (field (cadr (car f)) (value (cdr f))))
                         fields))
             '("    }")))))
    (join-strings
     (append
      (data-header "demo/backlog.sls"
                   "Schevana's own backlog as it once stood, for Tasks to"
                   "show.")
      '("" "exports (fill)" "" "import sch_tasks (*)" ""
        "fill(b: *Board) {")
      (apply append
             (map (lambda (x)
                    (case (car x)
                      [(add-task!) (task x)]
                      [(delete-task!)
                       (list (format "    remove(b, ~a)" (cadr x)))]
                      [(set-task!)
                       (map (lambda (o)
                              (format "    _w = waits_for(b, ~a, ~a)"
                                      (cadr x) o))
                            (value (cadddr x)))]
                      [(move-task!)
                       (list (format "    place(b, ~a, \"~a\", ~a)" (cadr x)
                                     (value (caddr x)) (cadddr x)))]
                      [else (fail "the backlog's ~s" x)]))
                  forms))
      '("}"))
     "\n")))
