;;; tools/aether/ports.ss — what tools/aether.ss makes of Schevana's
;;; libraries: each port's name, which is its module's under
;;; lib, and what it takes.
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
;;;   (quotable)               written so that a quote can hold it, and so a
;;;                            shader: with ae3d.shaderlib's words

;; The apps that have ports of their own, and where.
(homes! '(boids . "boids") '(boids3d . "boids3d") '(steering . "boids3d")
        '(clock_face . "clock")
        '(fireflies . "fireflies") '(life . "life")
        '(prism_relay . "prism_relay") '(prism_glass . "prism_relay")
        '(evening . "boids3d") '(rings . "rings")
        '(springies . "springies"))

;; The core's drawing, which lib/sch_draw provides.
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
  '(says "Prism Relay's bench, its solver, and the chambers made from their"
         "numbers.")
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
          (prism-swing-ease float)))

(port! 'prism_glass
  '(from "games/prism-relay/board.sls" "games/prism-relay/glass.sls")
  '(says "The paint of Prism Relay's glass, for the GPU and for here"
         "(glass_shader).")
  '(quotable)
  '(strip "prism-")
  '(imports "sch_core (put_pixel)"
            "ae3d.shaderlib (sin, cos, sqrt, floor, min, max, abs, float_of)"
            "ae3d.shaderlib (int_of, Floats, floats_at_i)" sch_shade)
  '(roots (prism-glass)))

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
         "screen, and the birds each tile lists.")
  '(strip "boids3d-")
  '(values boids3d-default-rules boids3d-span boids3d-haze boids3d-words
           boids3d-shape-words boids3d-tile boids3d-tile-most boids3d-space)
  '(extern (boids3d-rule (plist symbol) keyed () "plist_ref"))
  '(imports sch_core)
  '(roots (boids3d-steer) (boids3d-place) (boids3d-bin)
          (boids3d-steering plist)
          (boids3d-camera float float float)
          (boids3d-horizon float)))

(port! 'evening
  '(from "demo/boids3d/shaders.sls")
  '(says "The evening that Boids 3D's birds fly in, and the birds, for the"
         "GPU and for here (evening_shader).")
  '(quotable)
  '(strip "boids3d-")
  '(imports "sch_core (put_pixel)"
            "ae3d.shaderlib (sin, cos, sqrt, floor, min, max, abs, float_of)"
            "ae3d.shaderlib (int_of, Floats, floats_at_i)" sch_shade)
  '(roots (boids3d-view)))

;; (place and bin write through a procedure of their own, which a function
;; of one number can't be made of, so they stay the crew's)
(port! 'steering
  '(from "demo/boids3d/shaders.sls")
  '(says "A step of Boids 3D's flock for the GPU, which has no compute shader"
         "beside a view: one number of the next flock, by the flock as it is"
         "(steering_shader).")
  '(quotable)
  '(slots)
  '(strip "boids3d-")
  '(imports "ae3d.shaderlib (sqrt, floor, min, max, abs, float_of)"
            "ae3d.shaderlib (int_of, Floats, floats_at_i)" sch_shade)
  '(roots (boids3d-steer)))

(port! 'rings
  '(from "demo/rings.sls")
  '(says "Rings: six paints of the shader language. A paint is a function of"
         "a pixel here, as it is in Schevana's twin, its software GPU. The same"
         "functions are what the GPU runs, through a quote (rings_shader).")
  '(quotable)
  '(strip "rings-")
  '(as (rgb "pixel_of") (byte "byte_of"))
  '(imports "sch_core (put_pixel)"
            "ae3d.shaderlib (sin, cos, sqrt, floor, min, max, float_of, int_of)"
            sch_shade)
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
               (sort string<? (directory-list (at-upstream folder))))))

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

;; A pattern as the port has it: its ink, its paper or none, and its rows.
(define (pattern-text ink paper rows)
  (format "%~a|~a|~a" ink (or paper "") (join-strings rows "|")))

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
        "         palette_pattern, color_rule, base_keys)" ""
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
      '("// The pattern that the palette gives key, or \"\": its ink, its"
        "// paper, or none, and its rows."
        "palette_pattern(palette: string, key: string) -> string {"
        "    return match \"${palette}/${key}\" {")
      (apply append
             (map (lambda (p)
                    (map (lambda (c)
                           (format "        \"~a/~a\" -> \"~a\"" (car p) (car c)
                                   (pattern-text (caddr c) (cadddr c)
                                                 (cddddr c))))
                         (filter (lambda (c) (pair? (cdr c))) (caddr p))))
                  palettes))
      '("        _ -> \"\"" "    }" "}" "")
      '("// How the color key is made, when no palette gives it."
        "color_rule(key: string) -> Rule {" "    return match key {")
      (arms rules (lambda (r)
                    (format "Rule { from: \"~a\", into: \"~a\", t: ~a }"
                            (cadr r) (caddr r)
                            (number-text (cadddr r) 'float))))
      '("        _ -> Rule { from: \"\", into: \"\", t: 0.0 }" "    }" "}"))
     "\n")))

;; What Settings can change: the options each style honors, from its own list
;; or the common ones, those of its behaviors that the port has, and the
;; colors by group.
(data-port! 'sch_options
  (lambda ()
    (define settings-file "schevana/apps/settings.sls")
    (define common (cadr (made-value "schevana/core/theme.sls"
                                     'common-options)))
    ;; a palette for the dark needs the system's word on it
    (define left-out '(palette-dark))
    (define behaviors
      (let ([has '(title-double-click title-wheel drag-feedback bell menu-blink
                   menu-choose
                   menu-hover mouse-doc raise-on-click scrollbar-show
                   scrollbar-full scrollbar-input scrollbar-side
                   minimize-to desk-icon-expand)])
        (filter (lambda (o) (memq (car o) has))
                (cadr (made-value settings-file 'settings-behaviors)))))
    (define (settings-of name)
      (pairs-of (cdddr (car (forms-of 'define-style
                                      (list (style-file name)))))))
    ;; a setting's value in the style or in the one it is made from
    (define (given name key)
      (let* ([ps (settings-of name)] [quoted (list 'quote key)]
             [own (assoc quoted ps)] [parent (assoc ''parent ps)])
        (cond [own (cdr own)]
              [parent (given (cadr (cdr parent)) key)]
              [else #f])))
    ;; its list is Scheme, over the common options' names
    (define (options name)
      (let* ([x (given name 'options)]
             [os (if x (eval `(let ([common-options ',common]) ,x))
                     (map car common))])
        (remp (lambda (o) (memq (car o) left-out))
              (append (map (lambda (o) (if (pair? o) o (assq o common))) os)
                      behaviors))))
    (define (choice c)
      (format "~a|~a" (car c)
              (let ([v (cdr c)]) (if (number? v) (number->string v) v))))
    (define (line name o)
      (let ([kind (cddr o)] [own? (not (or (assq (car o) common)
                                           (assq (car o) behaviors)))])
        (format (string-append "        \"~a/~a\" -> option(\"~a\", \"~a\", "
                               "\"~a\", ~a, ~a, \"~a\")")
                name (car o) (car o) (cadr o)
                (cond [(assq (car o) behaviors) "Behavior"]
                      [own? "Own"]
                      [(memq (car kind) '(palette color)) "Colors"]
                      [(eq? (car kind) 'wallpaper) "Desktop"]
                      [(memq (car o) '(ui-font ui-font-size mono-font
                                  mono-font-size))
                       "Text"]
                      [else "Shape"])
                (if (number? (car kind)) (number-text (car kind) 'float) "0.0")
                (if (number? (car kind)) (number-text (cadr kind) 'float)
                    "0.0")
                (cond [(list? (car kind))
                       (join-strings
                        (map choice
                             ;; the bar in the margin goes with the Lisp
                             ;; machines' clicks, which are their styles',
                             ;; and none stands outside a window here
                             (remp (lambda (c) (memq (cdr c) '(bar outside)))
                                   (car kind)))
                        "|")]
                      [(eq? (car kind) 'bool) "On|yes|Off|no"]
                      [(eq? (car kind) 'typeface)
                       (join-strings
                        (map choice
                             (cadr (made-value settings-file
                                               'settings-typefaces)))
                        "|")]
                      [(eq? (car kind) 'wallpaper)
                       (join-strings
                        (map (lambda (f)
                               (format "~a|~a" (caddr f) (cadr f)))
                             (forms-of 'define-wallpaper
                                       (files-in "schevana/wallpapers")))
                        "|")]
                      [else ""]))))
    (define groups
      (cadr (find (lambda (x) (equal? (car x) ''color-groups))
                  (map cdr (forms-of 'theme-default! (list settings-file))))))
    (join-strings
     (append
      (data-header "schevana/styles and schevana/apps/settings.sls"
                   "What can be changed of each style: its options, by group,"
                   "and the colors.")
      '("" "exports (Option, option_keys, style_option, color_groups)" ""
        "// An option: from lo to hi for a number, or its choices, each its"
        "// title and its value."
        "struct Option { key: string, title: string, group: string, lo: float,"
        "                hi: float, choices: string }"
        ""
        "option(key: string, title: string, group: string, lo: float,"
        "       hi: float, choices: string) -> Option {"
        "    return Option { key: key, title: title, group: group, lo: lo,"
        "                    hi: hi, choices: choices }"
        "}" ""
        "// The options that a style honors, their keys with a space between."
        "option_keys(style: string) -> string {" "    return match style {")
      (map (lambda (n)
             (format "        \"~a\" -> \"~a\"" n
                     (join-strings (map (lambda (o) (symbol->string (car o)))
                                        (options n))
                                   " ")))
           style-names)
      '("        _ -> \"\"" "    }" "}" ""
        "style_option(style: string, key: string) -> Option {"
        "    return match \"${style}/${key}\" {")
      (apply append
             (map (lambda (n) (map (lambda (o) (line n o)) (options n)))
                  style-names))
      '("        _ -> option(\"\", \"\", \"\", 0.0, 0.0, \"\")" "    }" "}"
        ""
        "// The colors, by group: a title in capitals, then its keys."
        "color_groups() -> string[] {" "    out = make([]string, 0)")
      (apply append
             (map (lambda (g)
                    (map (lambda (x) (format "    out.push(\"~a\")" x)) g))
                  (cadr groups)))
      '("    return out" "}"))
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
        ;; a description made of one of the tree's files says where it is
        [(description)
         (case (if (pair? v) (car v) 'text)
           [(backlog-paragraph) (say "about" "titles")]
           [(backlog-blob) (say "about" "pasted_base64(titles)")]
           [(backlog-file)
            (say "about"
                 (text (string-append "https://github.com/paul-hammant/Schevana-port"
                                      "/blob/main/" (cadr v))))]
           [else (say "about" (text v))])]
        [else (say key (text (format "~a" v)))]))
    (define (task x)
      (let ([fields (pairs-of (cddr x))])
        (if (null? fields)
            (list (format "    _t = new_task(b, ~a)" (text (cadr x))))
            (append
             (if (member '(backlog-paragraph) (cddr x))
                 '("    titles = titles_over_and_over(b)")
                 '())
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
      '("" "exports (fill)" "" "import sch_tasks (*)"
        "import sch_long_text (*)" ""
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

;;; ---------------------------------------------------------------- styles

(define style-names
  '(adwaita cadr cons curses draft fold genera gnome halo interlisp lambda
    mac open-look reticle slab spine windows))
(define (style-file name) (format "schevana/styles/~a.sls" name))

;; Each style's settings that are plain values. One that is a rule, a list
;; or a procedure's name isn't here: sch_look gives the rules it needs.
(data-port! 'sch_looks
  (lambda ()
    (define (value v)   ; a setting as text, or #f
      (cond
        [(string? v) v]
        [(number? v) (number->string (if (integer? v) v (inexact v)))]
        [(boolean? v) (if v "yes" "no")]
        [(and (pair? v) (eq? (car v) 'quote) (symbol? (cadr v)))
         (symbol->string (cadr v))]
        ;; what is another setting's, whatever that is: "=text"
        [(and (pair? v) (eq? (car v) 'genera-same))
         (format "=~a" (cadr (cadr v)))]
        [(and (pair? v) (eq? (car v) 'theme-rule) (pair? (cadr v))
              (eq? (car (cadr v)) 'theme) (pair? (cadr (cadr v)))
              (eq? (car (cadr (cadr v))) 'quote))
         (format "=~a" (cadr (cadr (cadr v))))]
        [(and (pair? v) (eq? (car v) 'font))
         ;; a face, its size and how it is drawn
         (and (for-all (lambda (x) (or (string? x) (number? x)
                                       (and (pair? x) (eq? (car x) 'quote))))
                       (cdr v))
              (format "~a|~a" (cadr v) (caddr v)))]
        ;; a pattern, its ink, its paper or none, and its rows:
        ;; "%text||#.|.#"
        [(and (pair? v) (eq? (car v) 'stipple))
         (pattern-text (cadr (cadr v)) (and (caddr v) (cadr (caddr v)))
                       (cdddr v))]
        ;; a font made from another role's: "+ui|-3|bold"
        [(and (pair? v) (eq? (car v) 'theme-font-rule))
         (format "+~a|~a~a" (cadr (cadr v)) (caddr v)
                 (if (null? (cdddr v)) ""
                     (format "|~a" (cadr (cadddr v)))))]
        [else #f]))
    (define looks
      (map (lambda (name)
             (let ([x (car (forms-of 'define-style
                                     (list (style-file name))))])
               (list name (caddr x)
                     (filter cdr
                             (map (lambda (p) (cons (cadr (car p))
                                                    (value (cdr p))))
                                  (pairs-of (cdddr x)))))))
           style-names))
    (define (looks-lines)
      (apply append
             (map (lambda (l)
                    (append
                     (list "" (format "look_~a(key: string) -> string {"
                                      (snake (symbol->string (car l))))
                           "    return match key {")
                     (map (lambda (p) (format "        \"~a\" -> \"~a\""
                                              (car p) (escape (cdr p))))
                          (caddr l))
                     '("        _ -> \"\"" "    }" "}")))
                  looks)))
    (join-strings
     (append
      (data-header "schevana/styles"
                   "The styles: their titles, and the settings each gives"
                   "that are plain values, as text.")
      '("" "exports (style_names, style_title, style_setting)" ""
        "style_names() -> string[] {" "    names = make([]string, 0)")
      (map (lambda (l) (format "    names.push(\"~a\")" (car l))) looks)
      '("    return names" "}" "" "style_title(name: string) -> string {"
        "    return match name {")
      (map (lambda (l) (format "        \"~a\" -> \"~a\"" (car l) (cadr l)))
           looks)
      '("        _ -> \"\"" "    }" "}" ""
        "// What the style named gives key, or \"\" if it gives nothing."
        "style_setting(name: string, key: string) -> string {"
        "    return match name {")
      (map (lambda (l) (format "        \"~a\" -> look_~a(key)" (car l)
                               (snake (symbol->string (car l)))))
           looks)
      '("        _ -> \"\"" "    }" "}")
      (looks-lines))
     "\n")))

;; The bitmap fonts of the machines that some styles follow, each with its
;; own terms, which are written with it. A font is text, a glyph to a line:
;; its character, how far it moves the pen, where its box is, and its rows.
(define (font-terms path)
  (call-with-input-file (at-upstream path)
    (lambda (p)
      (let loop ([lines '()])
        (let ([l (get-line p)])
          (if (or (eof-object? l) (and (> (string-length l) 7)
                                         (string=? (substring l 0 8)
                                                   "(library")))
              (reverse lines)
              (loop (cons (string-append
                           "//" (let trim ([i 0])
                                  (if (and (< i (string-length l))
                                           (char=? (string-ref l i) #\;))
                                      (trim (+ i 1))
                                      (substring l i (string-length l)))))
                          lines))))))))

(define (font-port! module path name)
  (data-port! module
    (lambda ()
      (define fonts (cadr (made-value path name)))
      (define (glyph g)
        (join-strings
         (append (list (if (car g) (number->string (car g)) "-1"))
                 (map number->string (cdr g)))
         " "))
      (define (hex-rows g)
        (if (> (length g) 5)
            (string-append
             (join-strings (append (list (if (car g)
                                             (number->string (car g)) "-1"))
                                   (map number->string
                                        (list-head (cdr g) 4)))
                           " ")
             " "
             (join-strings (map (lambda (r) (number->string r 16))
                                (list-tail g 5))
                           " "))
            (glyph g)))
      (join-strings
       (append
        (data-header path)
        (font-terms path)
        '("" "exports (faces, face_text)" "" "import sch_core (*)" "")
        '("faces() -> string[] {" "    names = make([]string, 0)")
        (map (lambda (f) (format "    names.push(\"~a\")" (car f))) fonts)
        '("    return names" "}" ""
          "// The font's size, ascent and descent, then its glyphs."
          "face_text(name: string) -> string {" "    return match name {")
        (map (lambda (f n) (format "        \"~a\" -> face_~a()" (car f) n))
             fonts (iota (length fonts)))
        '("        _ -> \"\"" "    }" "}")
        (apply append
               (map (lambda (f n)
                      (list "" (format "face_~a() -> string {" n)
                            (format "    return \"~a ~a ~a;~a\"" (cadr f)
                                    (caddr f) (cadddr f)
                                    (join-strings (map hex-rows (cddddr f))
                                                  ";"))
                            "}"))
                    fonts (iota (length fonts)))))
       "\n"))))

(font-port! 'font_cadr "schevana/styles/cadr/fonts.sls" 'cadr-fonts)
(font-port! 'font_genera "schevana/styles/genera/fonts.sls" 'genera-fonts)
(font-port! 'font_interlisp "schevana/styles/interlisp/fonts.sls"
            'interlisp-fonts)
;; The CADR's 5X5, one number a character, its rows from the top down, six
;; bits each, the leftmost first.
(data-port! 'font_5x5
  (lambda ()
    (define path "schevana/styles/genera/font-5x5.sls")
    (define face (cdr (made-value path 'genera-5x5)))
    (define glyphs (cadr (cadddr face)))
    (join-strings
     (append
      (data-header path)
      (font-terms path)
      '("" "exports (glyph_5x5)" ""
        "// The bits of the character of this code, or 0."
        "glyph_5x5(code: int) -> int {" "    return match code {")
      (map (lambda (g i)
             (format "        ~a -> 0x~a" (+ i (car face))
                     (string-downcase (number->string g 16))))
           (vector->list glyphs) (iota (vector-length glyphs)))
      '("        _ -> 0" "    }" "}"))
     "\n")))

;; OLGX's glyphs by name: the character each is in its fonts.
(data-port! 'glyphs_open_look
  (lambda ()
    (define path "schevana/styles/open-look/fonts.sls")
    (join-strings
     (append
      (data-header path)
      (font-terms path)
      '("" "exports (glyph_code)" ""
        "// The character of the glyph named, or 0."
        "glyph_code(name: string) -> int {" "    return match name {")
      (map (lambda (g) (format "        \"~a\" -> ~a" (car g)
                               (char->integer (string-ref (cdr g) 0))))
           (cadr (made-value path 'open-look-glyph-strings)))
      '("        _ -> 0" "    }" "}"))
     "\n")))
(font-port! 'font_open_look "schevana/styles/open-look/fonts.sls"
            'open-look-fonts)

;; What a style's frame is drawn with, besides the core's drawing: the
;; window as sch_frame knows it, and the settings of the style in use.
(define frame-words
  '((draw-text (float float string ink font) plain float)
    (window-w (win) plain float)
    (window-h (win) plain float)
    (window-title (win) plain string)
    (window-app (win) plain string)
    (window-bg (win) plain ink)
    (maximized? (win) plain bool "is_maximized")
    (shaded? (win) plain bool "is_shaded")
    (window-covered? (win) plain bool "is_covered")
    (window-shadow (win float float float float float bool) plain void)
    (title-height () plain int)
    (app-color (string) plain ink)
    (color-readable-on (ink) plain ink "readable_on")
    (text-fit (string float font) plain string)
    (text-within (string float) plain string)
    (text-ink (string font) plain (tuple float float float float))
    (text-face-extent (font) plain (tuple float float))
    (font-ascent (font) plain float)
    (font-size (font) plain float)
    (font-family (font) plain string "font_face")
    (font (string float) plain font "face_of")
    (font-char-width (font) plain float)
    (get-font (font) plain font "font_itself")
    (draw-scale () plain float)
    (fill-gradient (float float float float ink ink) plain void)
    (stipple (ink ink string ...) stops ink 2 "stipple" "row")
    (rgb (int int int) plain ink "rgb_of")
    (color->fixnum (ink) plain int "ink_code")
    (color-rgba (ink) plain (tuple float float float float) "ink_parts")
    (ui-draw-glyph (float float float float (slice mark) symbol) plain void)
    (ui-control-height () plain int)
    (ui-glyph-size () plain float)
    (ui-frame-glyph (win symbol) plain symbol "frame_glyph")
    (ui-frame-scrollbar (win) plain void)
    (title-icon? (win) plain bool "has_title_icon")
    (title-icon (win float float float bool) plain void "draw_title_icon")
    (pop-up? (win) plain bool "is_pop_up")
    (theme (symbol) keyed
     ((adwaita-header symbol) (adwaita-window-buttons symbol)
      (adwaita-dark bool) (scrollbar-side symbol)
      (genera-label-font font) (genera-label-under symbol)
      (genera-label-align symbol) (genera-border int) (genera-margin int)
      (open-look-depth symbol) (open-look-focus symbol))
     "theme")))

;; A style's frame: its procedures, whichever of the six it has.
(define (frame-port! name files parts . more)
  (define (given key)   ; what more says for key, besides
    (let ([e (assq key more)]) (if e (cdr e) '())))
  (define (part p) (symbol-append name '- p))
  (define frame-types '(win float float float float bool symbol symbol))
  (apply port! (symbol-append 'style_ (string->symbol
                                       (snake (symbol->string name))))
         (cons 'from files)
         (list 'says (format "The ~a style's window frame." name))
         (list 'strip (format "~a-" name))
         '(imports sch_core sch_draw sch_frame)
         (cons 'extern (append (given 'extern-too) frame-words))
         (cons 'roots
               (append (map (lambda (p)
                              (cons (part p)
                                    (if (memq p '(draw-under draw-over))
                                        frame-types '(win))))
                            parts)
                       (given 'roots)))
         (cons 'values   ; the names of the colors it adds
               (map (lambda (c) (symbol-append (car c) '-names))
                    (given 'own-colors)))
         (remp (lambda (c) (memq (car c) '(extern-too roots))) more)))

(frame-port! 'slab '("schevana/styles/slab.sls")
             '(insets regions draw-under)
             '(as (slab-font "font_px")))
(frame-port! 'windows '("schevana/styles/windows.sls")
  '(radius regions draw-under draw-over)
  '(replace ((ui-title-icon win) (title-icon? win))
            (((ui-title-icon win) (+ x 12) (+ y (quotient (- th is) 2)) is
              (if focused? '() '(dim)))
             (title-icon win (+ x 12) (+ y (quotient (- th is) 2)) is
                         focused?))))

(frame-port! 'mac '("schevana/styles/mac.sls")
  '(radius regions draw-under draw-over)
  '(own-colors (mac-own-colors))
  '(roots (mac-own-colors symbol))
  '(replace ((ui-title-icon win) (title-icon? win))
            ((icon tx (+ y (/ (- th s) 2)) s (if focused? '() '(dim)))
             (title-icon win tx (+ y (/ (- th s) 2)) s focused?))))
(frame-port! 'lambda '("schevana/styles/lambda.sls")
             '(insets regions draw-under)
             '(as (lambda-lambda "mark_l")))
(frame-port! 'fold '("schevana/styles/fold.sls")
             '(insets regions draw-under))
(frame-port! 'draft '("schevana/styles/draft.sls")
             '(insets regions draw-under))
(frame-port! 'spine '("schevana/styles/spine.sls")
             '(insets radius regions draw-under draw-over))
(frame-port! 'cons '("schevana/styles/cons/cells.sls"
                     "schevana/styles/cons.sls")
             '(regions draw-under draw-over)
             '(own-colors (cons-own-colors))
             '(roots (cons-own-colors symbol)))
(frame-port! 'halo '("schevana/styles/halo.sls")
  '(insets bleed radius regions draw-under draw-over)
  '(replace
    ((apply linear-gradient x y (+ x w) (+ y h)
            (map (lambda (key) (alpha (if focused? key 'window-border) a))
                 '(accent accent-2)))
     (linear-gradient x y (+ x w) (+ y h)
                      (alpha (if focused? 'accent 'window-border) a)
                      (alpha (if focused? 'accent-2 'window-border) a)))))
(frame-port! 'reticle '("schevana/styles/reticle.sls")
  '(insets regions draw-under)
  '(as (reticle-font "label_font"))
  '(extern-too (text-fit-spaced (string float font float) plain string))
  '(replace
    ((define (reticle-snap v . how)
       (let ([k (reticle-k)])
         (/ ((if (pair? how) (car how) round) (* v k)) k)))
     (define (reticle-snap v) (let ([k (reticle-k)]) (/ (round (* v k)) k))))
    ((reticle-snap x ceiling) (reticle-snap-up x))
    ((reticle-snap y ceiling) (reticle-snap-up y))
    ((reticle-snap cx ceiling) (reticle-snap-up cx))
    ((reticle-snap cy ceiling) (reticle-snap-up cy))
    ((reticle-snap (+ x w) floor) (reticle-snap-down (+ x w)))
    ((reticle-snap (+ y h) floor) (reticle-snap-down (+ y h)))
    ((reticle-snap (+ cx cw) floor) (reticle-snap-down (+ cx cw)))
    ((reticle-snap (+ cy ch) floor) (reticle-snap-down (+ cy ch)))
    ((text-fit (string-upcase title) room reticle-font
               (lambda (s) (+ (text-width s reticle-font)
                              (* t (- (string-length s) 1)))))
     (text-fit-spaced (string-upcase title) room reticle-font t)))
  '(also (define (reticle-snap-up v)
           (let ([k (reticle-k)]) (/ (ceiling (* v k)) k)))
         (define (reticle-snap-down v)
           (let ([k (reticle-k)]) (/ (floor (* v k)) k)))))
(frame-port! 'curses '("schevana/styles/curses.sls")
             '(insets regions draw-under)
             '(inline-inner group))
(frame-port! 'genera '("schevana/styles/genera.sls")
             '(insets regions draw-under draw-over)
             '(own-colors (genera-own-colors))
             '(roots (genera-own-colors symbol)))
(frame-port! 'interlisp '("schevana/styles/interlisp.sls")
             '(insets regions draw-under draw-over)
             '(own-colors (interlisp-own-colors))
             '(roots (interlisp-own-colors symbol)))
(frame-port! 'open-look '("schevana/styles/open-look.sls")
  '(insets regions draw-under)
  '(extern-too (open-look-glyph-string (symbol) plain (opt string)
                                       "glyph_string"))
  '(replace ((and (window-ref win 'above #f) #t) (pop-up? win))
            ;; no window here has a footer
            ((if (window-ref win 'footer #f) (+ a (open-look-footer-h)) a) a))
  '(also (define (open-look-draw-footer win x y w h) (void)))
  '(as (open-look-pop-up? "is_pinned"))
  '(own-colors (open-look-own-colors))
  '(roots (open-look-own-colors symbol)))
(frame-port! 'adwaita '("schevana/styles/adwaita/window.sls"
                        "schevana/styles/adwaita/text.sls"
                        "schevana/styles/adwaita/colors.sls"
                        "schevana/styles/adwaita.sls")
  '(insets radius regions draw-under draw-over)
  '(own-colors (adwaita-own-colors adwaita-headerbar
                                  adwaita-headerbar-shade
                                  adwaita-scrollbar-outline
                                  adwaita-dialog adwaita-dim
                                  ;; GNOME's dash
                                  adwaita-dash adwaita-dash-hover
                                  adwaita-dash-checked
                                  adwaita-dash-text
                                  adwaita-overview adwaita-overview-hover
                                  adwaita-overview-entry
                                  adwaita-shell-bg adwaita-shell-text
                                  adwaita-shell-card adwaita-toast
                                  adwaita-popover adwaita-tooltip
                                  adwaita-sidebar adwaita-sidebar-border
                                  adwaita-headerbar-shade
                                  adwaita-scrollbar-outline adwaita-link
                                  adwaita-shell-dim adwaita-shell-border
                                  adwaita-shell-hover
                                  adwaita-shell-pressed
                                  ;; the controls
                                  adwaita-slider adwaita-link
                                  adwaita-destructive
                                  adwaita-destructive-ink
                                  adwaita-toggle))
  '(roots (adwaita-own-colors symbol))
  '(inline (adwaita-by-style))
  '(replace ((adwaita-by-style (theme 'bg-1) (theme 'adwaita-popover))
             (if (theme 'adwaita-dark) 'adwaita-popover 'bg-1))
            ((ui-title-icon win) (title-icon? win))
            ((icon tx (adwaita-center y hh s) s (if focused? '() '(dim)))
             (title-icon win tx (adwaita-center y hh s) s focused?))))
;;; The bars: a window is known to them by its name (what an area is called),
;;; and the desktop's own values come from sch_bars.

(define bar-words
  '((*focus* () plain (opt symbol) "focus_name")
    (hover-on? (symbol symbol) plain bool "is_hovered")
    (windows-by-age () plain (slice symbol))
    (window? (symbol) plain bool "is_window")
    (window-title (symbol) plain string "title_of")
    (visible? (symbol) plain bool "is_shown")
    (ui-draw-window-icon (symbol float float float (slice symbol)) plain void
                         "draw_window_icon")
    (screen-w () plain float)
    (screen-h () plain float)
    (clock-text () plain string "short_clock")
    (status-but-clock () plain (slice string))
    (who-state () plain string)
    (text-there ((opt string)) plain string)
    (fill-wallpaper (float float float float symbol ink ink) plain void)
    (window-count () plain int "how_many")
    (string-join ((slice string) string) plain string "joined")
    (text-widest ((slice string) font) plain float)
    (ui-wrap-lines (string float font int) plain (tuple (slice string) bool)
                   "wrapped")
    (theme (symbol) keyed
     ((mouse-doc bool) (wallpaper symbol) (genera-mouse-doc-lines int)
      (genera-mouse-doc-font font))
     "theme")))
(define bar-forms
  '(((equal? *hover* '(surface topbar launcher)) (hover-on? 'topbar 'launcher))
    ((equal? *hover* '(surface taskbar launcher))
     (hover-on? 'taskbar 'launcher))
    ((equal? *hover* (list 'surface 'taskbar win)) (hover-on? 'taskbar win))
    ((equal? *hover* (list 'surface 'taskbar what)) (hover-on? 'taskbar what))
    ((sort (lambda (a b) (< (window-id a) (window-id b))) *windows*)
     (windows-by-age))
    ((sort (lambda (a b) (< (window-id a) (window-id b)))
           (remp (lambda (w) (window-ref w 'icon-for)) *windows*))
     (windows-by-age))
    ;; the status comes as its strings, first to last
    ((filter string? (map cdr status)) status)
    ((length *windows*) (window-count))
    ((list doc) (list (text-there doc)))))

(define (bar-port! name files strip roots . more)
  (define (given key)
    (let ([e (assq key more)]) (if e (cdr e) '())))
  (apply port! name (cons 'from files)
         (list 'says (format "The desktop's bars, as ~a draws them." strip))
         (list 'strip strip)
         '(imports sch_core sch_draw sch_frame sch_bars)
         (cons 'extern (append (given 'extern-too) bar-words frame-words))
         (cons 'replace (append (given 'replace) bar-forms))
         (cons 'roots
               (map (lambda (r)
                      (let ([n (symbol->string r)])
                        (cond [(string-suffix? "topbar-areas" n)
                               (list r 'float)]
                              [(or (string-suffix? "taskbar-areas" n)
                                   (string-suffix? "line-areas" n))
                               (list r 'float 'string)]
                              [(string-suffix? "-height" n) (list r)]
                              [(string-suffix? "wallpaper" n)
                               (list r 'float 'float)]
                              [(string-suffix? "topbar" n)
                               (list r 'float '(slice region) 'bool
                                     '(opt string) '(slice string))]
                              [else
                               (list r 'float '(slice region) 'bool
                                     '(opt string) '(slice string)
                                     'string)])))
                    roots))
         (remp (lambda (c) (memq (car c) '(extern-too replace))) more)))

(bar-port! 'bars_plain
           '("schevana/desktop/topbar.sls" "schevana/desktop/taskbar.sls") ""
           '(topbar-areas draw-topbar taskbar-areas draw-taskbar))
(bar-port! 'bars_cons
           '("schevana/styles/cons/cells.sls" "schevana/styles/cons/desktop.sls"
             "schevana/styles/cons/widgets.sls")
           "cons-"
           '(cons-draw-topbar cons-taskbar-areas cons-draw-taskbar
             cons-draw-wallpaper)
           '(types (cons-pair-h! cdr-tint (opt ink))
                   (cons-pair! cdr-tint (opt ink))
                   (cons-nil! cross (opt ink))))
(bar-port! 'bars_gnome '("schevana/styles/gnome.sls") "gnome-"
  '(gnome-topbar-areas gnome-draw-topbar gnome-taskbar-areas
    gnome-draw-taskbar)
  '(also (define (gnome-clock-text) (clock-text)))
  '(replace ((eq? open? 'grid) open?)   ; its launcher is the grid
            ((gnome-status-strings doc status) (status-but-clock))))
(bar-port! 'bars_genera '("schevana/styles/genera.sls") "genera-"
  '(genera-who-line-areas genera-draw-who-line genera-doc-height)
  '(replace
    ((genera-who-state) (who-state))
    ((string-join (filter string? (map cdr status)) "  ")
     (string-join status "  "))))

;;; The controls: what the kit draws them with, a style's own where it has
;;; them. A control's flags say its state: hover, pressed, focused, checked,
;;; selected, disabled, primary, danger, quiet.

(define control-words
  '((ui-fade (ink) plain ink "faded")
    (flag-glyph (float float float float (slice symbol) symbol) plain void)
    (remq (symbol (slice symbol)) plain (slice symbol) "without_flag")
    (draw-shadow (float float float float float float) plain void
                 "soft_shadow")
    (open-look-font-glyph (int symbol) plain (opt (slice int))
                          "glyph_rows")
    (ui-glyph-size () plain float)
    (theme (symbol) keyed
     ((cons-chain bool) (adwaita-button-radius float)
      (genera-command-font font) (genera-standout-font font)
      (genera-choice-font font) (genera-choice-bold font)
      (genera-choice-heavy bool) (genera-margin-choice bool)
      (genera-hover-ink-gap bool) (genera-choice-side int)
      (genera-hover-nudge int) (genera-choice-padding int)
      (open-look-depth symbol))
     "theme")))
(define control-forms
  '(;; no slider here has a track of its own
    ((paint x (- cy 4) w 8) (void))
    ((paint x (- cy 3) w 6) (void))
    ((ui-draw-glyph x0 (+ y (/ (- h g) 2)) g g flags glyph)
     (flag-glyph x0 (+ y (/ (- h g) 2)) g g flags glyph))
    ((ui-draw-glyph x by b b '(primary) 'check)
     (flag-glyph x by b b '(primary) 'check))))

(define (control-port! name files strip parts . more)
  (define (given key)
    (let ([e (assq key more)]) (if e (cdr e) '())))
  (apply port! name (cons 'from files)
         (list 'says (format "Controls, as ~a draws them."
                             (if (string=? strip "ui-") "no style of its own"
                                 strip)))
         (list 'strip strip)
         '(imports sch_core sch_draw sch_frame)
         (cons 'extern (append (given 'extern-too) control-words frame-words))
         (cons 'replace (append (given 'replace) control-forms))
         (cons 'roots
               (append
                (map (lambda (p)
                       (case (cdr p)
                         [(button) (list (car p) 'float 'float 'float 'float
                                         '(slice symbol) '(opt string)
                                         '(opt symbol))]
                         [(slider) (list (car p) 'float 'float 'float 'float
                                         '(slice symbol) 'float 'bool)]
                         [(mark) (list (car p) 'float 'float 'float 'float
                                       '(slice symbol) '(opt string))]
                         [(tab) (list (car p) 'float 'float 'float 'float
                                      '(slice symbol) 'string)]
                         [(button-size) (list (car p) '(opt string)
                                              '(opt symbol))]
                         [(tabs-size) (list (car p) '(slice string))]
                         [else (list (car p) '(opt string))]))
                     parts)
                (given 'roots)))
         (remp (lambda (c) (memq (car c) '(extern-too replace roots))) more)))

(control-port! 'controls_plain '("schevana/kits/ui.sls") "ui-"
  '((ui-draw-button . button) (ui-button-size . button-size)
    (ui-draw-slider . slider)
    (ui-draw-checkbox . mark) (ui-checkbox-size . size)
    (ui-draw-toggle . mark) (ui-toggle-size . size)
    (ui-draw-tab . tab) (ui-tabs-size . tabs-size))
  '(own-colors (ui-own-colors text-disabled accent-ink primary-pressed
                              primary-hover chart-1 chart-2 chart-3 chart-4
                              chart-5 chart-6 chart-7 chart-8 chart-muted-1
                              chart-muted-2 chart-mark chart-share chart-rule
                              chart-flag chart-ok chart-level-1 chart-level-2
                              chart-level-3 chart-level-4 chart-level-5
                              chart-level-6 chart-level-7 chart-level-8))
  '(values ui-own-colors-names)
  '(roots (ui-own-colors symbol)))
(control-port! 'controls_adwaita
  '("schevana/styles/adwaita/controls.sls" "schevana/styles/adwaita/text.sls"
    "schevana/kits/ui.sls")
  "adwaita-"
  '((adwaita-button . button) (adwaita-button-size . button-size)
    (adwaita-slider . slider)
    (adwaita-checkbox . mark) (adwaita-checkbox-size . size)
    (adwaita-toggle . mark) (adwaita-toggle-size . size)
    (adwaita-tab . tab) (adwaita-tabs-size . tabs-size)))
(control-port! 'controls_cons
  '("schevana/styles/cons/cells.sls" "schevana/kits/ui.sls"
    "schevana/styles/cons/widgets.sls")
  "cons-"
  '((cons-button . button) (cons-button-size . button-size)
    (cons-slider . slider)
    (cons-checkbox . mark) (cons-checkbox-size . size)
    (cons-toggle . mark)
    (cons-tab . tab) (cons-tabs-size . tabs-size))
  '(replace ((ui-button-size* label glyph) (ui-button-size label glyph)))
  '(types (cons-pair-h! cdr-tint (opt ink)) (cons-nil! cross (opt ink))
          (cons-nil-h! cross (opt ink))))
(control-port! 'controls_genera
  '("schevana/styles/genera.sls" "schevana/styles/cadr.sls"
    "schevana/kits/px.sls")
  "genera-"
  '((genera-button . button) (genera-button-size . button-size)
    (genera-slider . slider) (cadr-slider . slider)
    (genera-checkbox . mark) (genera-checkbox-size . size)
    (genera-toggle . mark) (genera-toggle-size . size)
    (genera-tab . tab) (genera-tabs-size . tabs-size))
  '(replace ((and (pair? rule) (eq? (car rule) 'mac)) #f))
  '(also (define (ui-draw-focus x y w h flags r)
           (genera-focus x y w h flags r))))
(control-port! 'controls_open_look
  '("schevana/styles/open-look.sls" "schevana/kits/ui.sls")
  "open-look-"
  '((open-look-button . button) (open-look-button-size . button-size))
  '(extern-too (open-look-glyph-string (symbol) plain (opt string)
                                       "glyph_string")))

;;; The boards: wells, cards, chips, avatars, marks, due dates and progress,
;;; which the Tasks board is drawn with. A mark is a sign: its kind, and how
;;; many of how many bars a level has.

(define board-words
  '((sign-kind (sign) plain symbol) (sign-n (sign) plain int)
    (sign-of (sign) plain int) (dot-sign () plain sign)
    (initials (string) plain string)
    (person-color (string) plain ink)
    (scroll-inset (symbol) plain int)
    (font-bold (font) plain font "bolder")
    (genera-lozenge (float float string ink) plain void "lozenge")
    (char-whitespace? (char) plain bool "is_blank")
    (text-draw-centered (float float float float string ink font) plain
                        void)
    (theme (symbol) keyed
     ((floating-opacity float) (adwaita-header symbol) (progress-height int))
     "theme")))
(define board-forms
  '(((ui-initials name) (initials name))
    ((apply genera-hover a)
     (genera-hover (car a) (cadr a) (caddr a) (cadddr a)))
    ((ui-draw-glyph (+ (car a) (/ (- (caddr a) g) 2))
                    (+ (cadr a) (/ (- (cadddr a) g) 2)) g g
                    (if (memq 'hover flags) '(danger hover) '())
                    'cross)
     (flag-glyph (+ (car a) (/ (- (caddr a) g) 2))
                 (+ (cadr a) (/ (- (cadddr a) g) 2)) g g
                 (if (memq 'hover flags) '(danger hover) '())
                 'cross))
    ((if (pair? mark) (car mark) mark) (sign-kind mark))
    ((cadr mark) (sign-n mark))
    ((caddr mark) (sign-of mark))
    ((ui-draw-mark (+ x 10) (+ y (/ (- hh m) 2)) m 'dot dot)
     (ui-draw-mark (+ x 10) (+ y (/ (- hh m) 2)) m (dot-sign) dot))
    ((ui-draw-mark (+ x g) (+ y (/ (- hh m) 2)) m 'dot dot)
     (ui-draw-mark (+ x g) (+ y (/ (- hh m) 2)) m (dot-sign) dot))
    ((ui-draw-mark* x y s mark color) (plain-mark x y s mark color))
    ((app-color (string->symbol label)) (app-color label))
    ((app-color (string->symbol (string-downcase name))) (person-color name))
    ((ui-scrollbar-inset 'left) (scroll-inset 'left))
    ((ui-scrollbar-inset 'right) (scroll-inset 'right))
    ((font (font-family f) (font-size f) 'bold) (font-bold f))))

(define (board-port! name files strip parts . more)
  (define (given key)
    (let ([e (assq key more)]) (if e (cdr e) '())))
  (define box '(float float float float (slice symbol)))
  (apply port! name (cons 'from files)
         (list 'says (format "A board's parts, as ~a draws them."
                             (if (string=? strip "ui-") "no style of its own"
                                 strip)))
         (list 'strip strip)
         (append '(imports sch_core sch_draw sch_frame sch_board)
                 (given 'imports-too))
         '(never next)
         (cons 'extern (append (given 'extern-too) board-words control-words
                               frame-words))
         (cons 'replace (append (given 'replace) board-forms))
         (cons 'roots
               (map (lambda (p)
                      (cons (car p)
                            (case (cdr p)
                              [(box) box]
                              [(named) (append box '(string))]
                              [(progress) (append box '(float))]
                              [(size) '(string bool)]
                              [(areas) '(float float float float)]
                              [(avatar-size) '((slice symbol) string)]
                              [(mark) '(float float float sign ink)]
                              [(due) '(float float float string symbol font)]
                              [(column) (append box
                                                '(string int (opt ink)
                                                         string))]
                              [(slot) '(float float float float)]
                              [(link) (append box '(float bool))]
                              [else '()])))
                    parts))
         (remp (lambda (c) (memq (car c) '(extern-too imports-too replace)))
               more)))

(board-port! 'boards_plain '("schevana/kits/ui.sls") "ui-"
  '((ui-draw-surface . box) (ui-draw-chip . named) (ui-chip-size . size)
    (ui-draw-card . box) (ui-card-radius . none) (ui-card-pad . none)
    (ui-draw-avatar . named) (ui-avatar-size . avatar-size)
    (ui-draw-progress . progress) (ui-draw-mark . mark) (ui-draw-due . due)
    (ui-mark-size . none)
    (ui-draw-board-column . column) (ui-board-column-insets . none)
    (ui-board-header-height . none) (ui-board-card-insets . none)
    (ui-draw-board-slot . slot))
  '(replace ((let trim ([i 0] [j (string-length name)])
               (cond [(and (< i j) (char-whitespace? (string-ref name i)))
                      (trim (+ i 1) j)]
                     [(and (< i j)
                           (char-whitespace? (string-ref name (- j 1))))
                      (trim i (- j 1))]
                     [else (app-color (string->symbol
                                       (string-downcase
                                        (substring name i j))))]))
             (person-color name))))
(board-port! 'boards_adwaita
  '("schevana/styles/adwaita/fields.sls"
    "schevana/styles/adwaita/controls.sls"
    "schevana/styles/adwaita/popups.sls" "schevana/styles/adwaita/text.sls"
    "schevana/kits/ui.sls")
  "adwaita-"
  '((adwaita-surface . box) (adwaita-chip . named) (adwaita-chip-size . size)
    (adwaita-card . box) (adwaita-card-radius . none)
    (adwaita-avatar . named) (adwaita-progress . progress)
    (ui-draw-board-column . column))
  '(also (define (ui-draw-surface x y w h flags)
           (adwaita-surface x y w h flags))
         (define (ui-card-radius) (adwaita-card-radius))))
(board-port! 'boards_cons
  '("schevana/styles/cons/cells.sls" "schevana/styles/cons/widgets.sls"
    "schevana/styles/cons/popups.sls" "schevana/styles/cons/board.sls"
    "schevana/kits/ui.sls")
  "cons-"
  '((cons-surface . box) (cons-chip . named) (cons-chip-size . size)
    (cons-chip-areas . areas)
    (cons-card . box) (cons-card-pad . none) (cons-avatar . named)
    (cons-progress . progress) (cons-board-column . column)
    (cons-board-column-insets . none) (cons-board-header-height . none)
    (cons-board-card-insets . none) (cons-board-slot . slot)
    (cons-board-link . link))
  '(also (define (ui-draw-surface x y w h flags) (cons-surface x y w h flags))
         (define (ui-chip-areas x y w h) (cons-chip-areas x y w h))
         (define (ui-board-header-height) (cons-board-header-height)))
  '(types (cons-pair-h! cdr-tint (opt ink)) (cons-nil! cross (opt ink))
          (cons-nil-h! cross (opt ink))))
(board-port! 'boards_genera
  '("schevana/styles/genera.sls" "schevana/styles/cadr.sls"
    "schevana/kits/px.sls" "schevana/kits/ui.sls")
  "genera-"
  '((genera-surface . box) (genera-chip . named) (genera-chip-size . size)
    (genera-card . box) (genera-avatar . named)
    (genera-avatar-size . avatar-size)
    (genera-progress . progress) (cadr-progress . progress)
    (genera-mark . mark) (genera-due . due)
    (ui-draw-board-column . column) (genera-board-slot . slot))
  '(types (genera-box ink (slice ink)))
  '(replace ((and (pair? rule) (eq? (car rule) 'mac)) #f))
  '(imports-too boards_plain)
  '(extern-too (plain-mark (float float float sign ink) plain float
                           "draw_mark"))
  '(also (define (ui-draw-surface x y w h flags)
           (genera-surface x y w h flags))
         (define (ui-chip-areas x y w h) (genera-chip-areas x y w h))
         (define (ui-draw-mark x y s mark color)
           (genera-mark x y s mark color))))

;;; The fields, drop-downs, scroll bars and the rows of tables and trees.

(define table-words
  '((sorted? ((opt symbol)) plain bool "is_sorted")
    (ink-of (symbol) plain ink "ink")
    (genera-italic-of (font) plain font "italic_of")
    (ui-small-glyph-size () plain float "small_glyph_size")
    (ui-scrollbar-width () plain int "scrollbar_width")
    (clamp (float float float) plain float "clamped")
    (text-widest ((slice string) font) plain float "widest")
    (theme (symbol) keyed
     ((genera-heading-font font) (genera-heading-underline bool)
      (genera-shadow bool) (scrollbar-show symbol))
     "theme")))

(define table-forms
  '(((or (memq 'join-left flags) (memq 'join-right flags)) #f)
    ;; a field's text is in the text's own font: none here is large
    ((if (memq 'large flags) 'heading 'ui) 'ui)
    ((list 'edit (+ x left) (+ y top) (max 0 (- w left 8))
           (max 0 (- h top top)) font)
     (list 'edit (+ x left) (+ y top) (max 0 (- w left 8))
           (max 0 (- h top top))))
    ((list 'edit (+ x left) (+ y top) (max 0 (- w left 9))
           (max 0 (- h top top)) font)
     (list 'edit (+ x left) (+ y top) (max 0 (- w left 9))
           (max 0 (- h top top))))
    ((list 'edit (+ x left) (+ y top) (max 0 (- w left 3))
           (max 0 (- h top top)) font)
     (list 'edit (+ x left) (+ y top) (max 0 (- w left 3))
           (max 0 (- h top top))))
    ((list 'edit (+ x left) (+ y top) (max 0 (- w left right))
           (max 0 (- h top top)) font)
     (list 'edit (+ x left) (+ y top) (max 0 (- w left right))
           (max 0 (- h top top))))
    ((list-ref a 5) 'ui)
    ((or dir (memq 'hover flags)) (or (sorted? dir) (memq 'hover flags)))
    ((and (on? 'open) ink) (if (on? 'open) (ink-of ink) #f))
    ('((ink . text)) (list (cons 'ink 'text)))
    ('((ink . cons-ink)) (list (cons 'ink 'cons-ink)))
    ;; glyphs in the ink their flags give
    ((ui-draw-glyph (- (+ x w) 6 s) (+ y (/ (- h s) 2)) s s flags
                    'chevron-down)
     (flag-glyph (- (+ x w) 6 s) (+ y (/ (- h s) 2)) s s flags
                 'chevron-down))
    ((ui-draw-glyph (if right? (- tx 4 g) (+ end 4)) (+ y (/ (- h g) 2)) g g
                    '(hover) dir)
     (flag-glyph (if right? (- tx 4 g) (+ end 4)) (+ y (/ (- h g) 2)) g g
                 '(hover) dir))
    ((ui-draw-glyph (+ (car t) (/ (- (caddr t) g) 2)) (+ y (/ (- h g) 2)) g g
                    (if (memq 'hover flags) '(hover) '(quiet))
                    (if (memq 'expanded flags) 'chevron-down 'chevron-right))
     (flag-glyph (+ (car t) (/ (- (caddr t) g) 2)) (+ y (/ (- h g) 2)) g g
                 (if (memq 'hover flags) '(hover) '(quiet))
                 (if (memq 'expanded flags) 'chevron-down 'chevron-right)))))

(define (table-port! name files strip parts . more)
  (define (given key)
    (let ([e (assq key more)]) (if e (cdr e) '())))
  (define box '(float float float float (slice symbol)))
  (apply port! name (cons 'from files)
         (list 'says (format "Fields, drop-downs, scroll bars and tables, \
                              as ~a draws them."
                             (if (string=? strip "ui-") "no style of its own"
                                 strip)))
         (list 'strip strip)
         '(imports sch_core sch_draw sch_frame sch_table_words)
         (cons 'never (append '(thumbless?) (given 'never)))
         (cons 'extern (append (given 'extern-too) table-words control-words
                               frame-words))
         (cons 'replace (append (given 'replace) table-forms control-forms))
         (cons 'roots
               (map (lambda (p)
                      (cons (car p)
                            (case (cdr p)
                              [(box) box]
                              [(labeled) (append box '(string))]
                              [(labels) '((slice string))]
                              [(bar) (append box '(float float))]
                              [(bar-areas) '(float float float float float
                                                   float)]
                              [(header) (append box '(string (opt symbol)))]
                              [(divider) '(float float float (slice symbol))]
                              [(tree-row) (append box '(float int))]
                              [(tree-areas) '(float float float float int)]
                              [else '()])))
                    parts))
         (remp (lambda (c) (memq (car c) '(extern-too replace never))) more)))

(table-port! 'tables_plain '("schevana/kits/ui.sls") "ui-"
  '((ui-draw-field . box) (ui-text-box-areas . box)
    (ui-draw-dropdown . labeled) (ui-dropdown-size . labels)
    (ui-draw-scrollbar . bar) (ui-scrollbar-areas . bar-areas)
    (ui-draw-table-header . header) (ui-draw-table-row . box)
    (ui-draw-table-divider . divider) (ui-draw-tree-row . tree-row)
    (ui-tree-areas . tree-areas) (ui-draw-dim . box)
    (ui-table-cell-inset . none)))
(table-port! 'tables_adwaita
  '("schevana/styles/adwaita/controls.sls"
    "schevana/styles/adwaita/fields.sls" "schevana/styles/adwaita/popups.sls"
    "schevana/styles/adwaita/text.sls" "schevana/kits/ui.sls")
  "adwaita-"
  '((adwaita-field . box) (adwaita-text-box-areas . box)
    (adwaita-dropdown . labeled) (adwaita-dropdown-size . labels)
    (adwaita-scrollbar . bar) (adwaita-scrollbar-areas . bar-areas)
    (adwaita-table-header . header) (adwaita-table-row . box)
    (adwaita-table-divider . divider) (adwaita-table-cell-inset . none)
    (ui-draw-tree-row . tree-row))
  '(as (adwaita-box "fill_paper"))
  '(also (define (ui-draw-table-row x y w h flags)
           (adwaita-table-row x y w h flags))))
(table-port! 'tables_cons
  '("schevana/styles/cons/cells.sls" "schevana/styles/cons/widgets.sls"
    "schevana/styles/cons/board.sls" "schevana/styles/cons/popups.sls"
    "schevana/kits/ui.sls")
  "cons-"
  '((cons-field . box) (cons-text-box-areas . box)
    (cons-dropdown . labeled) (cons-dropdown-size . labels)
    (cons-scrollbar . bar) (cons-scrollbar-areas . bar-areas)
    (cons-table-header . header) (cons-table-row . box)
    (cons-table-cell-inset . none) (cons-tree-row . tree-row))
  '(also (define (ui-text-box-areas x y w h flags)
           (cons-text-box-areas x y w h flags))
         (define (ui-scrollbar-areas x y w h start size)
           (cons-scrollbar-areas x y w h start size))
         (define (ui-draw-table-row x y w h flags)
           (cons-table-row x y w h flags)))
  '(types (cons-pair-h! cdr-tint (opt ink)) (cons-nil! cross (opt ink))
          (cons-nil-h! cross (opt ink))))
(table-port! 'tables_interlisp
  '("schevana/styles/interlisp.sls" "schevana/kits/ui.sls") "ui-"
  '((interlisp-scrollbar . bar)))
(table-port! 'tables_genera
  '("schevana/styles/genera.sls" "schevana/styles/cadr.sls"
    "schevana/kits/px.sls" "schevana/kits/ui.sls")
  "genera-"
  '((genera-field . box) (genera-text-box-areas . box)
    (genera-dropdown . labeled) (genera-dropdown-size . labels)
    (genera-scrollbar . bar) (genera-scrollbar-areas . bar-areas)
    (cadr-scrollbar . bar) (cadr-scrollbar-areas . bar-areas)
    (genera-table-header . header) (genera-table-row . box)
    (genera-tree-row . tree-row) (genera-dim . box))
  '(as (genera-box "draw_box"))
  '(types (genera-box ink (slice ink)))
  '(replace ((and (pair? rule) (eq? (car rule) 'mac)) #f))
  '(also (define (ui-draw-table-row x y w h flags)
           (genera-table-row x y w h flags))
         (define (ui-draw-dim x y w h flags) (genera-dim x y w h flags))
         (define (ui-draw-focus x y w h flags r)
           (genera-focus x y w h flags r))
         (define (ui-scrollbar-areas x y w h start size)
           (if (eq? (theme 'scrollbar-show) 'bar)
               (cadr-scrollbar-areas x y w h start size)
               (genera-scrollbar-areas x y w h start size)))))

;;; What pops up, and what a page is made of besides: tooltips, dialogs,
;;; calendars, banners and radio buttons.

(define popup-words
  '((ui-wrap-lines (string float font int) plain (tuple (slice string) bool)
                   "wrap_lines")
    (ui-label-lines (string float font) plain (slice string) "label_lines")
    (line-count (string) plain int)
    (hint-size (string float) plain (tuple float float))
    (button-widths ((slice string)) plain (slice float))
    (banner-button ((opt string)) plain (tuple float float))
    (dialog-labels () plain (slice string))
    (ui-button-size ((opt string) (opt symbol)) plain (tuple float float)
                    "button_size")
    (theme (symbol) keyed
     ((genera-panel-border int) (genera-standout-font font)
      (genera-command-font font) (genera-heading-font font)
      (genera-heading-underline bool) (genera-shadow bool)
      (genera-choice-side int) (genera-hover-nudge int)
      (genera-hover-ink-gap bool) (adwaita-dark bool))
     "theme")))
(define popup-forms
  '(((fold-left (lambda (n c) (if (char=? c #\newline) (+ n 1) n))
                1 (string->list text))
     (line-count text))
    ;; an area has four numbers: a grid's fourth is its cell's again
    ((grid ,(+ x 10) ,gy ,cell) (grid ,(+ x 10) ,gy ,cell ,cell))
    ((grid ,gx ,gy ,cell) (grid ,gx ,gy ,cell ,cell))
    ((let ([l (cons-flag flags 'labels)]) (if l (cdr l) '()))
     (dialog-labels))
    ((adwaita-lines (lambda (line) (+ x 10)) (+ y 6)
                    (adwaita-tooltip-lines text) #xffffff 'ui)
     (left-lines (+ x 10) (+ y 6) (adwaita-tooltip-lines text) #xffffff 'ui))
    ((adwaita-lines (lambda (line) tx) (+ ly lh 2)
                    (ui-label-lines hint (max 0 (- (+ x w) tx)) 'ui-small)
                    (ink 'text-dim) 'ui-small)
     (left-lines tx (+ ly lh 2)
                 (ui-label-lines hint (max 0 (- (+ x w) tx)) 'ui-small)
                 (ink 'text-dim) 'ui-small))
    ((adwaita-lines (lambda (line)
                      (adwaita-center (car m) (caddr m)
                                      (text-width line 'ui)))
                    (cadr m) (ui-dialog-lines message (caddr m)) 'text 'ui)
     (centered-lines (car m) (caddr m) (cadr m)
                     (ui-dialog-lines message (caddr m)) 'text 'ui))
    ((apply text-draw-centered (append t (list title 'text 'ui-bold)))
     (text-draw-centered (car t) (cadr t) (caddr t) (cadddr t) title 'text
                         'ui-bold))
    ((apply adwaita-text-centered (append t (list title 'text 'ui-bold)))
     (adwaita-text-centered (car t) (cadr t) (caddr t) (cadddr t) title 'text
                            'ui-bold))
    ((apply text-draw-centered
            (append t (list title 'text (theme 'genera-standout-font))))
     (text-draw-centered (car t) (cadr t) (caddr t) (cadddr t) title 'text
                         (theme 'genera-standout-font)))
    ((string (string-ref "MTWTFSS" i))
     (substring "MTWTFSS" i (+ i 1)))
    ((map (lambda (l)
            (let-values ([(bw bh) (ui-button-size l #f)]) (max bw 88)))
          labels)
     (button-widths labels))
    ((if label (ui-button-size label #f) (values 0 0)) (banner-button label))
    ((ui-label-size '(hint wrap) hint tw) (hint-size hint tw))
    ((and close 'window-bg) (if close (ink-of 'window-bg) #f))
    ((ui-draw-radio* x y w h (remq 'hover flags) label hint icon)
     (ui-draw-radio x y w h (remq 'hover flags) label hint icon))))

(define (popup-port! name files strip parts . more)
  (define (given key)
    (let ([e (assq key more)]) (if e (cdr e) '())))
  (define box '(float float float float (slice symbol)))
  (apply port! name (cons 'from files)
         (list 'says (format "Tooltips, dialogs, calendars, banners and radio \
                              buttons, as ~a draws them."
                             (if (string=? strip "ui-") "no style of its own"
                                 strip)))
         (list 'strip strip)
         (append '(imports sch_core sch_draw sch_frame sch_table_words
                           sch_popup_words)
                 (given 'imports-too))
         ;; no radio button here has an icon
         (cons 'never (append '(icon icon?) (given 'never)))
         (cons 'extern (append (given 'extern-too) popup-words table-words
                               control-words frame-words))
         (cons 'replace (append (given 'replace) popup-forms table-forms
                                control-forms))
         (cons 'roots
               (map (lambda (p)
                      (cons (car p)
                            (case (cdr p)
                              [(box) box]
                              [(text) (append box '(string))]
                              [(text-size) '(string)]
                              [(radio) (append box '(string (opt string) bool))]
                              [(radio-size) '(string (opt string) bool float)]
                              [(dialog) (append box '(string string))]
                              [(dialog-size) '(string string (slice string))]
                              [(dialog-areas) '(float float float float
                                                      (slice string))]
                              [(banner) (append box '(string (opt string)))]
                              [(banner-areas) '(float float float float string
                                                      (opt string))]
                              [(areas) '(float float float float)]
                              [else '()])))
                    parts))
         (remp (lambda (c) (memq (car c) '(extern-too imports-too replace
                                                      never)))
               more)))

(popup-port! 'popups_plain '("schevana/kits/ui.sls") "ui-"
  '((ui-draw-tooltip . text) (ui-tooltip-size . text-size)
    (ui-draw-radio . radio) (ui-radio-size . radio-size)
    (ui-draw-dialog . dialog) (ui-dialog-size . dialog-size)
    (ui-dialog-areas . dialog-areas) (ui-draw-scrim . box)
    (ui-draw-banner . banner) (ui-banner-areas . banner-areas)
    (ui-banner-height . none)
    (ui-draw-calendar . text) (ui-calendar-size . none)
    (ui-calendar-areas . areas) (ui-draw-day . text)
    (ui-draw-panel . box) (ui-draw-suggestion . text)))
(popup-port! 'popups_interlisp
  '("schevana/styles/interlisp.sls" "schevana/kits/ui.sls") "ui-"
  '((ui-draw-tooltip . text) (ui-draw-dialog . dialog)
    (ui-draw-calendar . text) (interlisp-panel . box))
  '(types (ui-dialog-areas labels (slice string)))
  '(also (define (ui-draw-panel x y w h flags)
           (interlisp-panel x y w h flags))))
(popup-port! 'popups_adwaita
  '("schevana/styles/adwaita/controls.sls" "schevana/styles/adwaita/popups.sls"
    "schevana/styles/adwaita/pages.sls" "schevana/styles/adwaita/text.sls"
    "schevana/kits/ui.sls")
  "adwaita-"
  '((adwaita-tooltip . text) (adwaita-tooltip-size . text-size)
    (adwaita-radio . radio) (adwaita-radio-size . radio-size)
    (adwaita-dialog . dialog) (adwaita-dialog-size . dialog-size)
    (adwaita-dialog-areas . dialog-areas) (adwaita-scrim . box)
    (adwaita-banner . banner) (adwaita-banner-height . none)
    (adwaita-calendar . text) (adwaita-day . text)
    (adwaita-panel . box) (adwaita-suggestion . text))
  '(extern-too (widest-of (float (slice float)) plain float))
  '(replace ((apply max 60 (adwaita-dialog-button-widths labels))
             (widest-of 60 (adwaita-dialog-button-widths labels))))
  '(also (define (ui-draw-panel x y w h flags)
           (adwaita-panel x y w h flags))
         (define (ui-dialog-areas x y w h labels)
           (adwaita-dialog-areas x y w h labels))
         (define (left-lines x y lines color font)
           (for-each (lambda (line i)
                       (adwaita-text x (+ y (* i (font-line-height font))) line
                                     color font))
                     lines (iota (length lines))))
         (define (centered-lines x w y lines color font)
           (for-each (lambda (line i)
                       (adwaita-text (adwaita-center x w
                                                     (text-width line font))
                                     (+ y (* i (font-line-height font))) line
                                     color font))
                     lines (iota (length lines))))))
(popup-port! 'popups_cons
  '("schevana/styles/cons/cells.sls" "schevana/styles/cons/widgets.sls"
    "schevana/styles/cons/popups.sls" "schevana/kits/ui.sls")
  "cons-"
  '((cons-tooltip . text) (cons-tooltip-size . text-size)
    (cons-dialog . dialog) (cons-dialog-size . dialog-size)
    (cons-dialog-areas . dialog-areas) (cons-scrim . box) (cons-day . text)
    (ui-draw-calendar . text)
    (cons-panel . box) (ui-draw-suggestion . text))
  '(also (define (ui-draw-panel x y w h flags) (cons-panel x y w h flags))
         (define (ui-draw-highlight x y w h flags)
           (cons-highlight x y w h flags))
         (define (ui-dialog-areas x y w h labels)
           (cons-dialog-areas x y w h labels)))
  '(types (cons-pair-h! cdr-tint (opt ink)) (cons-pair-h! car-tint (opt ink))
          (cons-pair! car-tint (opt ink)) (cons-pair! cdr-tint (opt ink))
          (cons-nil! cross (opt ink))
          (cons-nil-h! cross (opt ink))))
(popup-port! 'popups_genera
  '("schevana/styles/genera.sls" "schevana/styles/cadr.sls"
    "schevana/kits/px.sls" "schevana/kits/ui.sls")
  "genera-"
  '((genera-tooltip . text) (genera-tooltip-size . text-size)
    (genera-radio . radio)
    (genera-dialog . dialog) (genera-dialog-size . dialog-size)
    (genera-dialog-areas . dialog-areas)
    (genera-banner . banner)
    (genera-calendar . text) (genera-calendar-size . none)
    (genera-calendar-areas . areas) (genera-day . text)
    (genera-panel . box) (ui-draw-suggestion . text))
  '(as (genera-box "draw_box"))
  '(types (genera-box ink (slice ink)))
  ;; what is inverted is ink, with what is written on it in paper
  '(replace ((and (pair? rule) (eq? (car rule) 'mac)) #f)
            ((ui-draw-highlight-over x y w h '())
             (begin
               (fill-box (+ x 2) (+ y 2) (- w 4) (- h 4) 'text)
               (draw-text (+ x 8) (+ y (/ (- h (font-line-height 'ui)) 2))
                          (text-fit label (- w 16) 'ui) 'window-bg 'ui))))
  '(also (define (ui-draw-panel x y w h flags) (genera-panel x y w h flags))
         (define (ui-draw-highlight x y w h flags)
           (genera-highlight x y w h flags))
         (define (ui-draw-focus x y w h flags r)
           (genera-focus x y w h flags r))
         (define (ui-dialog-areas x y w h labels)
           (genera-dialog-areas x y w h labels))
         (define (ui-calendar-areas x y w h)
           (genera-calendar-areas x y w h))))

;;; The menus: where each entry goes and how it is drawn. A menu and an entry
;;; are sch_menu's; an entry's area is called by its place, #0 and on.

(define menu-words
  '((menu-x (menu) plain float)
    (menu-y (menu) plain float)
    (menu-filter (menu) plain string)
    (menu-filter? (menu) plain bool "menu_filters")
    (menu-shell? (menu) plain bool "is_shell_menu")
    (menu-entries (menu) plain (slice entry))
    (menu-icon-size (menu font) plain float)
    (entry? (entry) plain bool "is_entry")
    (entry-name (entry int) plain symbol)
    (entry-name? (symbol) plain bool "is_entry_name")
    (entry-at (menu symbol) plain entry)
    (entry-label (entry) plain string)
    (entry-icon? (entry) plain bool "has_icon")
    (entry-icon (entry float float float) plain void "draw_entry_icon")
    (menu-entry-ready? (entry) plain bool "is_ready")
    (menu-label-text (string) plain string)
    (menu-label-key (string) plain (opt string))
    (menu-label-width (string font) plain float)
    (menu-key-font () plain font)
    (menu-snap (float) plain float)
    (menu-ink (bool bool bool) plain ink)
    (string-suffix? (string string) plain bool "ends_with")
    (screen-w () plain float) (screen-h () plain float)
    (desktop-rect () plain (tuple float float float float))
    (clamp (float float float) plain float "clamped")
    (ui-fade (ink) plain ink "faded")
    (draw-shadow (float float float float float float) plain void
                 "soft_shadow")
    (theme (symbol) keyed
     ((menu-font font) (menu-hint-font font) (menu-item-height int)
      (menu-separator-height int) (menu-pad int) (menu-text-x int)
      (menu-min-width int) (menu-width-extra int) (menu-highlight symbol)
      (menu-highlight-extra int) (menu-highlight-outset int)
      (menu-align symbol) (menu-text-top bool) (menu-keys bool)
      (menu-fit-filter bool) (menu-filter-hint string)
      (menu-ink ink) (menu-ink-unready ink)
      (genera-shadow bool) (genera-panel-border int)
      (genera-separator-rule bool) (genera-hover-nudge int)
      (text-caret symbol))
     "theme")))
;; A toast's box is a record here: its place, its text and its color.
(define toast-words
  '((toasts () plain (slice toast))
    (toast-text (toast) plain string) (toast-color (toast) plain symbol)
    (toast-box (float float float float string symbol) plain banner)
    (toast-x (banner) plain float) (toast-y (banner) plain float)
    (toast-w (banner) plain float) (toast-h (banner) plain float)
    (toast-says (banner) plain string) (toast-ink (banner) plain ink)))
(define toast-forms
  '((*toasts* (toasts))
    ((vector-ref t 1) (toast-text t))
    ((vector-ref t 2) (toast-color t))
    ((vector (- (+ dx dw) tw 12) y tw h text (vector-ref t 2))
     (toast-box (- (+ dx dw) tw 12) y tw h text (toast-color t)))
    ((vector-ref b 0) (toast-x b)) ((vector-ref b 1) (toast-y b))
    ((vector-ref b 2) (toast-w b)) ((vector-ref b 3) (toast-h b))
    ((vector-ref b 4) (toast-says b)) ((vector-ref b 5) (toast-ink b))
    ((vector-ref (cadr bs) 1) (toast-y (cadr bs)))))

(define menu-forms
  '(((pair? e) (entry? e))
    ((pair? (car es)) (entry? (car es)))
    ((if (pair? (car es)) i 'separator) (entry-name (car es) i))
    ((fixnum? what) (entry-name? what))
    ((fixnum? (car a)) (entry-name? (car a)))
    ((list->vector (menu-entries m)) (menu-entries m))
    ((vector-ref es what) (entry-at m what))
    ((vector-ref es i) (entry-at m i))
    ((car e) (entry-label e))
    ((car (vector-ref es what)) (entry-label (entry-at m what)))
    ((menu-entry-icon e) (entry-icon? e))
    ((menu-entry-icon (vector-ref es what)) (entry-icon? (entry-at m what)))
    ((icon (+ x (theme 'menu-text-x)) (+ y (/ (- h is) 2)) is '())
     (entry-icon e (+ x (theme 'menu-text-x)) (+ y (/ (- h is) 2)) is))
    ((icon (+ x 18) (+ y (/ (- h is) 2)) is '())
     (entry-icon (entry-at m what) (+ x 18) (+ y (/ (- h is) 2)) is))
    ((icon (+ px tx) (+ y (/ (- c is) 2)) is '())
     (entry-icon e (+ px tx) (+ y (/ (- c is) 2)) is))
    ((cdar areas) (cdr (car areas)))
    ((apply ui-draw-panel (append (cdar areas) '((menu))))
     (menu-panel (car areas)))
    ((apply interlisp-panel (append (cdar areas) '((menu))))
     (menu-panel (car areas)))
    ;; the ink of an entry's words, by what it is
    ((theme (cond [(not (menu-entry-ready? e)) 'menu-ink-unready]
                  [(not sel?) 'menu-ink]
                  [(and (memq 'outline flags) (memq 'pressed flags))
                   'menu-ink-pressed]
                  [else 'menu-ink-selected]))
     (menu-ink (menu-entry-ready? e) sel?
               (and (memq 'outline flags) (memq 'pressed flags))))
    ;; a caret that is a block of ink, not the cell inverted
    ((px-invert ex ty (font-char-width font) lh)
     (fill-box ex ty (font-char-width font) lh 'text))
    ((not (theme 'menu-keys)) (not (theme 'menu-keys)))
    ((menu-hint-font) (theme 'menu-hint-font))
    ((theme 'menu-filter-hint) (menu-hint))
    ((and (menu-filter? m) (theme 'menu-fit-filter) (theme 'menu-filter-hint))
     (and (menu-filter? m) (theme 'menu-fit-filter)
          (not (string=? (menu-hint) ""))))
    ((or (theme 'menu-filter-hint) (not (string=? (menu-filter m) "")))
     (or (not (string=? (menu-hint) ""))
         (not (string=? (menu-filter m) ""))))))

;; Menus and toasts, which stand on the same panels. The menu's and the
;; toasts' procedures are the style's, or the desktop's where it has none.
(define (menu-port! name files strip menu toasts . more)
  (define (given key)
    (let ([e (assq key more)]) (if e (cdr e) '())))
  (apply port! name (cons 'from files)
         (list 'says (format "Menus and toasts, as ~a draws them."
                             (if (string=? strip "") "no style of its own"
                                 strip)))
         (list 'strip strip)
         '(imports sch_core sch_draw sch_frame sch_menu sch_toasts)
         (cons 'extern (append (given 'extern-too)
                               '((menu-hint () plain string))
                               menu-words toast-words control-words
                               frame-words))
         (cons 'replace (append (given 'replace) toast-forms menu-forms))
         (cons 'also
               (append (given 'also)
                       '((define (menu-panel a)
                           (ui-draw-panel (cadr a) (caddr a) (cadddr a)
                                          (list-ref a 4) '(menu))))))
         (list 'roots (list (car menu) 'menu)
               (list (cadr menu) 'menu '(slice region) 'symbol
                     '(slice symbol))
               (list (car toasts))
               (list (cadr toasts) '(slice banner)))
         (remp (lambda (c) (memq (car c) '(extern-too replace also))) more)))

(define desktop-menu '(menu-areas draw-menu))
(define desktop-toasts '(toast-boxes draw-toasts))

(menu-port! 'menus_plain
            '("schevana/desktop/menu.sls" "schevana/desktop/toasts.sls"
              "schevana/kits/ui.sls")
            "" desktop-menu desktop-toasts)
(menu-port! 'menus_adwaita
            '("schevana/desktop/menu.sls" "schevana/desktop/toasts.sls"
              "schevana/styles/adwaita/popups.sls")
            "adwaita-" desktop-menu desktop-toasts
            '(also (define (ui-draw-panel x y w h flags)
                     (adwaita-panel x y w h flags))
                   (define (ui-draw-highlight x y w h flags)
                     (adwaita-highlight x y w h flags))
                   (define (ui-draw-separator x y w h flags)
                     (adwaita-separator x y w h flags))))
(menu-port! 'menus_genera
            '("schevana/desktop/menu.sls" "schevana/desktop/toasts.sls"
              "schevana/styles/genera.sls" "schevana/kits/px.sls")
            "" desktop-menu desktop-toasts
            '(types (genera-box ink (slice ink)))
            '(replace ((and (pair? rule) (eq? (car rule) 'mac)) #f))
            '(also (define (ui-draw-panel x y w h flags)
                     (genera-panel x y w h flags))
                   (define (ui-draw-highlight x y w h flags)
                     (genera-highlight x y w h flags))
                   (define (ui-draw-separator x y w h flags)
                     (genera-separator x y w h flags))))
(menu-port! 'menus_cons
            '("schevana/styles/cons/cells.sls" "schevana/kits/ui.sls"
              "schevana/styles/cons/widgets.sls"
              "schevana/styles/cons/popups.sls"
              "schevana/styles/cons/desktop.sls")
            "cons-" '(cons-menu-areas cons-draw-menu)
            '(cons-toast-boxes cons-draw-toasts)
            '(as (cons-menu-filter! "filter_field"))
            '(replace
              ((vector (- (+ dx dw) tw (* 2 (cons-space))) y tw h
                       text
                       (vector-ref t 2))
               (toast-box (- (+ dx dw) tw (* 2 (cons-space))) y tw h text
                          (toast-color t)))
              ((ui-draw-field x y w h '(focused))
               (cons-ring! x y w h 'accent 2))
              ;; the field's text is a quote's room in
              ((car (ui-text-box-areas x y w h '()))
               (list 'edit (+ x (cons-mark-room)) y
                     (max 0 (- w (* 2 (cons-mark-room)))) h)))
            '(also (define (ui-draw-panel x y w h flags)
                     (cons-panel x y w h flags)))
            '(types (cons-pair-h! cdr-tint (opt ink))
                    (cons-nil! cross (opt ink))
                    (cons-nil-h! cross (opt ink))))
(menu-port! 'menus_gnome
            '("schevana/styles/gnome.sls" "schevana/styles/adwaita/controls.sls"
              "schevana/styles/adwaita/colors.sls"
              "schevana/styles/adwaita/popups.sls")
            "gnome-" '(gnome-menu-areas gnome-draw-menu)
            '(gnome-toast-boxes gnome-draw-toasts)
            '(as (gnome-menu-filter "filter_field")
                 (gnome-menu-icon-size "shell_icon_size")
                 (gnome-menu-label-width "shell_label_width"))
            '(replace ((vector (+ dx (floor (/ (- dw bw) 2))) y bw h
                               (text-fit (vector-ref t 1) (- bw 24) 'ui)
                               (vector-ref t 2))
                       (toast-box (+ dx (floor (/ (- dw bw) 2))) y bw h
                                  (text-fit (toast-text t) (- bw 24) 'ui)
                                  (toast-color t)))
                      ((gnome-shell-menu? m) (menu-shell? m)))
            '(also (define (ui-draw-panel x y w h flags)
                     (adwaita-panel x y w h flags))))
;; GNOME's launcher. A tile and a page's dot are known by their names.
(port! 'grid_gnome
  '(from "schevana/styles/gnome.sls" "schevana/styles/adwaita/text.sls"
         "schevana/styles/adwaita.sls" "schevana/styles/adwaita/colors.sls")
  '(says "GNOME's app grid: where its search entry, its tiles and its pages'"
         "dots are, and how it draws them.")
  '(strip "gnome-")
  '(imports sch_core sch_draw sch_frame sch_menu sch_grid)
  (cons 'extern
        (append '((page-name (int) plain symbol)
                  (tile-name (int int int) plain symbol)
                  (dot? (symbol) plain bool "is_dot")
                  (page-of (symbol) plain int)
                  (tile-of ((slice entry) symbol) plain entry)
                  (tile-is? (symbol int) plain bool "is_tile")
                  (grid-hover? (symbol) plain bool "is_under_pointer")
                  (entry-initial (entry) plain string))
                menu-words frame-words))
  '(replace ((cons 'page k) (page-name k))
            ((+ (* page per) j) (tile-name page per j))
            ((equal? *hover* (list 'surface 'app-grid what))
             (grid-hover? what))
            ((pair? what) (dot? what)) ((cdr what) (page-of what))
            ((list->vector entries) entries)
            ((vector-ref es what) (tile-of es what))
            ((eqv? what sel) (tile-is? what sel))
            ((ui-draw-app-icon ix iy s '() (cadr e)) (entry-icon e ix iy s))
            ((cadr e) (entry-icon? e))
            ((string (char-upcase (string-ref (car e) 0))) (entry-initial e))
            ((car e) (entry-label e)))
  '(roots (gnome-app-grid-areas int int)
          (gnome-draw-app-grid (slice entry) (slice region) string bool int
                               int)))
(menu-port! 'menus_interlisp '("schevana/styles/interlisp.sls"
                               "schevana/desktop/toasts.sls"
                               "schevana/kits/ui.sls")
            "interlisp-" '(interlisp-menu-areas interlisp-draw-menu)
            desktop-toasts
            '(replace
              ((or (eq? tag 'launcher)
                   (and (pair? tag) (eq? (car tag) 'window)))
               (menu-shell? m))
              ((menu-tag m) 0)
              ((list i (+ x 1) ey (- w 2) ih)
               (list (entry-name (car es) i) (+ x 1) ey (- w 2) ih))
              ((filter pair? es) (filter entry? es)))
            '(also (define (ui-draw-panel x y w h flags)
                     (interlisp-panel x y w h flags))))
