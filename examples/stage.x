; stage.x -- What the explainer scenes share: their colours and cells, named
; figures on a stage, beats of actions, and the three ways to run them
; (gfx/figure, gfx/scene)
;
; A scene includes this file and hands stage-main its title, its steps and
; what to print of its last frame:
;
;   (include-once "./stage.x")
;   (stage-main "title" steps (fn (_ figures) ...))
;
; Each episode draws a part of x with the same definitions, so a refresher
; shows the earlier episode's picture.

(import gfx/canvas)
(import gfx/figure)
(import gfx/scene)
(import x/num/float)
(import x/num/float/literal)
(import x/num/float f-add f-sub f-mul)
(import x/sys/posix)
(import x/core/doors int+)

; --- Figures ---------------------------------------------------------------

(def stage-blue (list 88 196 221))
(def stage-gold (list 240 190 80))
(def stage-pink (list 209 71 189))
(def stage-grey (list 150 150 150))
(def stage-dark (list 20 40 60))

; A cell SIDE across about X Y, outlined in COLOUR.
(def stage-cell
  (fn (_ x y side colour)
    (Figure shift (Figure fill (Figure stroke (Figure square side) colour 0.05) stage-dark) x y)))

; A box from X0 Y0 to X1 Y1, outlined in COLOUR: a cell drawn narrow.
(def stage-box
  (fn (_ x0 y0 x1 y1 colour)
    (Figure fill (Figure stroke (Figure polygon (list (list x1 y1) (list x0 y1) (list x0 y0) (list x1 y0))) colour 0.05)
                 stage-dark)))

; TEXT, a capital HEIGHT high, about X Y.
(def stage-text (fn (_ text x y height) (Figure shift (Figure label text height) x y)))

(def stage-arrow (fn (_ x0 y0 x1 y1 colour) (Figure stroke (Figure arrow x0 y0 x1 y1) colour 0.05)))

; The dot a pointer leaves from, at X Y.
(def stage-dot
  (fn (_ x y colour) (Figure shift (Figure fill (Figure stroke (Figure circle 0.08) colour 0.02) colour) x y)))

; --- Objects drawn compact -------------------------------------------------
;
; An object is its header, a strip of three narrow boxes, then its data
; cells, each 0.9 across.  X is the middle of the first data cell.  N names
; the object: its figures are N with s0 s1 s2 (the strip), f and r (a pair's
; cells) or d (an atom's).  VERB is the action each figure is placed with.

(def stage-strip
  (fn (_ verb n x y colour)
    (stage-all
      (List map
        (fn (_ c)
          (verb (Str8 append n (first c))
                (stage-box (f-sub x (first (rest c))) (f-sub y 0.45) (f-sub x (first (rest (rest c)))) (f-add y 0.45) colour)))
        (list (list "s0" 0.81 0.69) (list "s1" 0.69 0.57) (list "s2" 0.57 0.45))))))

(def stage-pair
  (fn (_ verb n x y head data)
    (stage-all (list (stage-strip verb n x y head)
                     (verb (Str8 append n "f") (stage-cell x y 0.9 data))
                     (verb (Str8 append n "r") (stage-cell (f-add x 0.9) y 0.9 data))))))

(def stage-atom
  (fn (_ verb n x y head data)
    (stage-all (list (stage-strip verb n x y head) (verb (Str8 append n "d") (stage-cell x y 0.9 data))))))

; --- Objects at a scale ----------------------------------------------------
;
; As stage-pair and stage-atom draw them, K times the size: a strip of
; three narrow boxes, then data cells 0.9 K across.  X is the middle of the
; first data cell.

(def stage-kbox
  (fn (_ x y k a b colour)
    (stage-box (f-sub x (f-mul k a)) (f-sub y (f-mul k 0.45)) (f-sub x (f-mul k b)) (f-add y (f-mul k 0.45)) colour)))

(def stage-kstrip
  (fn (_ verb n x y k colour)
    (stage-all (list (verb (Str8 append n "s0") (stage-kbox x y k 0.81 0.69 colour))
                     (verb (Str8 append n "s1") (stage-kbox x y k 0.69 0.57 colour))
                     (verb (Str8 append n "s2") (stage-kbox x y k 0.57 0.45 colour))))))

; The flags box of the object at X Y, filled with COLOUR.
(def stage-kflags
  (fn (_ verb n x y k colour)
    ((fn (_ x0 x1 y0 y1)
       (verb (Str8 append n "s2")
             (Figure fill (Figure stroke (Figure polygon (list (list x1 y1) (list x0 y1) (list x0 y0) (list x1 y0))) colour 0.05)
                          colour)))
     (f-sub x (f-mul k 0.57)) (f-sub x (f-mul k 0.45)) (f-sub y (f-mul k 0.45)) (f-add y (f-mul k 0.45)))))

(def stage-kcell (fn (_ x y k colour) (stage-cell x y (f-mul 0.9 k) colour)))

(def stage-kpair
  (fn (_ verb n x y k head data)
    (stage-all (list (stage-kstrip verb n x y k head)
                     (verb (Str8 append n "f") (stage-kcell x y k data))
                     (verb (Str8 append n "r") (stage-kcell (f-add x (f-mul 0.9 k)) y k data))))))

(def stage-katom
  (fn (_ verb n x y k head data)
    (stage-all (list (stage-kstrip verb n x y k head) (verb (Str8 append n "d") (stage-kcell x y k data))))))

; nil in the cell about X Y: a slash from its lower left to its upper right.
(def stage-knil
  (fn (_ verb name x y k)
    (verb name
      (Figure stroke (Figure line (f-sub x (f-mul 0.45 k)) (f-sub y (f-mul 0.45 k)) (f-add x (f-mul 0.45 k)) (f-add y (f-mul 0.45 k)))
                     stage-grey 0.05))))

; The pointer out of the rest cell of the pair at X Y onto the strip of the
; pair at NX on the same line.
(def stage-kalong
  (fn (_ verb n x y nx k colour)
    (stage-all (list (verb (Str8 append n "-dot") (stage-dot (f-add x (f-mul 0.9 k)) y colour))
                     (verb (Str8 append n "-to") (stage-arrow (f-add x (f-mul 0.9 k)) y (f-sub nx (f-mul 0.81 k)) y colour))))))

; A ring K across about X Y: a cell's mark.  Drawn over the cell, it leaves
; what is in the cell to be seen.
(def stage-ring (fn (_ x y k) (Figure stroke (Figure shift (Figure square k) x y) stage-pink 0.08)))

; The names a pair, an atom or a pointer is drawn under, and every one of
; NAMES faded out.
(def stage-pair-names (fn (_ n) (List map (fn (_ s) (Str8 append n s)) (list "s0" "s1" "s2" "f" "r"))))
(def stage-ptr-names (fn (_ n) (List map (fn (_ s) (Str8 append n s)) (list "-dot" "-0" "-1" "-2" "-to"))))
(def stage-gone (fn (_ names) (stage-all (List map stage-out names))))

(def stage-digits(list "0" "1" "2" "3" "4" "5" "6" "7" "8" "9"))

; A pointer from its dot at the first of POINTS, each (X Y), along straight
; lines to an arrowhead at the last.  N names it: N-dot, N-0, N-1 ... and
; N-to.
(def stage-path
  (fn (_ verb n points colour)
    (stage-all
      (pair
        (verb (Str8 append n "-dot") (stage-dot (first (first points)) (first (rest (first points))) colour))
        ((fn (self ps k)
           ((fn (_ a b)
              (if (null? (rest (rest ps)))
                (list (verb (Str8 append n "-to") (stage-arrow (first a) (first (rest a)) (first b) (first (rest b)) colour)))
                (pair (verb (Str8 append n "-" (List ref k stage-digits))
                            (Figure stroke (Figure line (first a) (first (rest a)) (first b) (first (rest b))) colour 0.05))
                      (self (rest ps) (int+ k 1)))))
            (first ps) (first (rest ps))))
         points 0)))))

; The chain's link from the heap unit of the object at X1 to the heap unit
; of the one at X2, both on the line Y: up, across and down onto it.
(def stage-link
  (fn (_ verb n x1 x2 y colour)
    (stage-path verb n
      (list (list (f-sub x1 0.75) y) (list (f-sub x1 0.75) (f-add y 1.0))
            (list (f-sub x2 0.75) (f-add y 1.0)) (list (f-sub x2 0.75) (f-add y 0.45)))
      colour)))

; A data pointer from the cell at X on the line Y, down to LOW, across and
; up onto the strip of the object at AX.
(def stage-under
  (fn (_ verb n x ax y low colour)
    (stage-path verb n
      (list (list x y) (list x low) (list (f-sub ax 0.63) low) (list (f-sub ax 0.63) (f-sub y 0.45)))
      colour)))

; The pointer out of the cell at X Y, onto the top of the strip of the
; object at AX AY: its dot and its arrow.
(def stage-down
  (fn (_ verb n x y ax ay colour)
    (stage-all (list (verb (Str8 append n "-dot") (stage-dot x y colour))
                     (verb (Str8 append n "-to") (stage-arrow x y (f-sub ax 0.63) (f-add ay 0.45) colour))))))

; A figure with nothing of it showing: what a figure fades in from.
(def stage-clear (fn (_ fig) ((Figure fade-out fig) 1)))

; --- The stage -------------------------------------------------------------
;
; A state is the named figures on the stage, in the order they are drawn:
; ((NAME . FIGURE) ...).  An action is a function of a state that answers
; (NAMES ANIMATIONS STATE): the names it animates, their animations, and the
; state once they are done.  A beat runs its actions together.

(def stage-get
  (fn (self state name)
    (match ((null? state) ())
           ((str=? (first (first state)) name) (rest (first state)))
           (#t (self (rest state) name)))))

(def stage-del
  (fn (self state name)
    (match ((null? state) ())
           ((str=? (first (first state)) name) (rest state))
           (#t (pair (first state) (self (rest state) name))))))

; NAME's figure becomes FIG where it stands in the order, or is added last.
(def stage-set
  (fn (self state name fig)
    (match ((null? state) (list (pair name fig)))
           ((str=? (first (first state)) name) (pair (pair name fig) (rest state)))
           (#t (pair (first state) (self (rest state) name fig))))))

(def stage-has?
  (fn (self names name)
    (match ((null? names) #f)
           ((str=? (first names) name) #t)
           (#t (self (rest names) name)))))

; FIG fades in as NAME.
(def stage-in
  (fn (_ name fig)
    (fn (_ state) (list (list name) (list (Figure morph (stage-clear fig) fig)) (stage-set state name fig)))))

; FIG slides in as NAME from DX to its right, fading in on the way.
(def stage-from
  (fn (_ name fig dx)
    (fn (_ state)
      (list (list name) (list (Figure morph (Figure shift (stage-clear fig) dx 0) fig)) (stage-set state name fig)))))

; FIG is drawn in as NAME, from its first point on.
(def stage-draw
  (fn (_ name fig)
    (fn (_ state) (list (list name) (list (Figure create fig)) (stage-set state name fig)))))

; NAME fades out and is gone; no NAME, nothing happens.
(def stage-out
  (fn (_ name)
    (fn (_ state)
      ((fn (_ old)
         (if (null? old)
           (list () () state)
           (list (list name) (list (Figure fade-out old)) (stage-del state name))))
       (stage-get state name)))))

; NAME becomes FIG by a morph; no NAME, FIG fades in.
(def stage-to
  (fn (_ name fig)
    (fn (_ state)
      ((fn (_ old)
         (if (null? old)
           ((stage-in name fig) state)
           (list (list name) (list (Figure morph old fig)) (stage-set state name fig))))
       (stage-get state name)))))

; NAME's figure fades out as FIG fades in under the same name: how text
; changes.
(def stage-swap
  (fn (_ name fig)
    (fn (_ state)
      ((fn (_ old)
         (if (null? old)
           ((stage-in name fig) state)
           (list (list name)
                 (list (Figure fade-out old) (Figure morph (stage-clear fig) fig))
                 (stage-set state name fig))))
       (stage-get state name)))))

; The line of words under the stage becomes TEXT.
(def stage-say (fn (_ text) (stage-swap "caption" (stage-text text 0 -3.5 0.26))))

; The list of ACTIONS as one action: each acts on the state the one before
; it left.
(def stage-all
  (fn (_ actions)
    (fn (_ state)
      (List fold
        (fn (_ acc action)
          ((fn (_ did)
             (list (List append (first acc) (first did))
                   (List append (first (rest acc)) (first (rest did)))
                   (first (rest (rest did)))))
           (action (first (rest (rest acc))))))
        (list () () state)
        actions))))

; The actions run together over SECONDS; with none, the stage is held.
(def stage-beat
  (fn (_ seconds . actions)
    (fn (_ state play wait)
      ((fn (_ done)
         ((fn (_ names animations next)
            (do (if (null? animations)
                  (wait (List map rest state) seconds)
                  (play (List map rest
                          (List fold
                            (fn (_ kept entry) (if (stage-has? names (first entry)) kept (List append kept (list entry))))
                            () state))
                        animations seconds))
                next))
          (first done) (first (rest done)) (first (rest (rest done)))))
       ((stage-all actions) state)))))

; --- Running ---------------------------------------------------------------

; Every step in turn, from an empty stage: the figures at the end.  A
; stage collects the heap as it plays and waits.
(def stage-run
  (fn (_ steps play wait)
    (List map rest (List fold (fn (_ state step) (step state play wait)) () steps))))

; The steps gone straight to their ends, the heap collected after each.
(def stage-ends
  (fn (_ steps)
    (stage-run steps
               (fn (_ figures animations seconds) (do (Heap collect) figures))
               (fn (_ figures seconds) (do (Heap collect) figures)))))

(def stage-live
  (fn (_ front title steps)
    (def stage (Scene open front title 1280 720 20))
    ; An empty stage first, long enough to open the page or the window.
    (Scene wait stage () 4)
    (stage-run steps
               (fn (_ figures animations seconds) (Scene play stage figures animations seconds))
               (fn (_ figures seconds) (Scene wait stage figures seconds)))
    (Scene close stage)))

; SCENES picks how to run: unset, the steps go straight to their ends and
; STILL is handed the last frame's figures; web plays them in a browser,
; the page's address on stderr; sdl in a window, on a host with SDL3.
(def stage-main
  (fn (_ title steps still)
    ((fn (_ how)
       (match
         ((null? how) (still (stage-ends steps)))
         ((str=? how "web") (do (import window/web) (stage-live Web title steps)))
         ((str=? how "sdl") (do (import window/sdl) (stage-live Sdl title steps)))
         (#t (still (stage-ends steps)))))
     (Sys getenv "SCENES"))))
