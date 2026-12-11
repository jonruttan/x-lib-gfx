; heap-chain.x -- What the header's first unit holds: the link that strings
; every object made on a base into one chain (gfx/figure, gfx/scene)
;
; Usage:
;   x -f examples/heap-chain.x
;       draws the last frame and prints how many figures it holds and one
;       pixel of it
;
;   SCENES=web x -f examples/heap-chain.x
;       plays it in a browser; the page's address is printed on stderr
;
;   SCENES=sdl x -f examples/heap-chain.x
;       plays it in a window, on a host with SDL3
;
; What it shows is x-expr's include/x-obj.h and src/x-obj.c: the heap slot
; of the header and the two stores x_obj_alloc makes to link a new object
; in front of the base's chain; and src/x-heap.c's walk of a chain.

(include-once "./stage.x")
(import x/core/doors int+)

; --- Pointers drawn as paths -----------------------------------------------

(def hc-digits (list "0" "1" "2" "3" "4" "5" "6" "7" "8" "9"))

; A pointer from its dot at the first of POINTS, each (X Y), along straight
; lines to an arrowhead at the last.  N names it: N-dot, N-0, N-1 ... and
; N-to.
(def hc-path
  (fn (_ verb n points colour)
    (stage-all
      (pair
        (verb (Str8 append n "-dot") (stage-dot (first (first points)) (first (rest (first points))) colour))
        ((fn (self ps k)
           ((fn (_ a b)
              (if (null? (rest (rest ps)))
                (list (verb (Str8 append n "-to") (stage-arrow (first a) (first (rest a)) (first b) (first (rest b)) colour)))
                (pair (verb (Str8 append n "-" (List ref k hc-digits))
                            (Figure stroke (Figure line (first a) (first (rest a)) (first b) (first (rest b))) colour 0.05))
                      (self (rest ps) (int+ k 1)))))
            (first ps) (first (rest ps))))
         points 0)))))

; nil in the heap unit of the object at X Y: a slash across its narrow box.
(def hc-nil
  (fn (_ x y) (Figure stroke (Figure line (f-sub x 0.81) (f-sub y 0.45) (f-sub x 0.69) (f-add y 0.45)) stage-grey 0.04)))

; The chain's link from the heap unit of the object at X1 to the heap unit
; of the one at X2, both on the line Y: up, across and down onto it.
(def hc-link
  (fn (_ verb n x1 x2 y)
    (hc-path verb n
      (list (list (f-sub x1 0.75) y) (list (f-sub x1 0.75) (f-add y 1.0))
            (list (f-sub x2 0.75) (f-add y 1.0)) (list (f-sub x2 0.75) (f-add y 0.45)))
      stage-grey)))

; A data pointer from the cell at X on the line Y, down to LOW, across and
; up onto the strip of the object at AX.
(def hc-under
  (fn (_ verb n x ax y low)
    (hc-path verb n
      (list (list x y) (list x low) (list (f-sub ax 0.63) low) (list (f-sub ax 0.63) (f-sub y 0.45)))
      stage-pink)))

; --- Episode 3's list ------------------------------------------------------
;
; As episode 3 left it before its last step: three pairs along y 1 at
; x = -3.4, -0.6 and 2.2, their atoms along y -1, and the pair pushed and
; popped, grey, at -6.2.

(def hc-along
  (fn (_ verb n x y nx colour)
    (stage-all (list (verb (Str8 append n "-dot") (stage-dot (f-add x 0.9) y colour))
                     (verb (Str8 append n "-to") (stage-arrow (f-add x 0.9) y (f-sub nx 0.81) y colour))))))

(def hc-list
  (fn (_ verb)
    (stage-all
      (list (stage-pair verb "p1" -3.4 1.0 stage-gold stage-blue)
            (stage-atom verb "a1" -3.4 -1.0 stage-gold stage-blue)
            (verb "a1-text" (stage-text "42" -3.4 -1.0 0.27))
            (stage-pair verb "p2" -0.6 1.0 stage-gold stage-blue)
            (stage-atom verb "a2" -0.6 -1.0 stage-gold stage-blue)
            (verb "a2-text" (stage-text "'a'" -0.6 -1.0 0.27))
            (stage-pair verb "p3" 2.2 1.0 stage-gold stage-blue)
            (stage-atom verb "a3" 2.2 -1.0 stage-gold stage-blue)
            (verb "a3-dot" (stage-dot 2.2 -1.0 stage-grey))
            (verb "a3-to" (stage-arrow 2.2 -1.0 2.2 -1.95 stage-grey))
            (verb "a3-text" (stage-text "\"hello\"" 2.2 -2.2 0.2))
            (stage-pair verb "p0" -6.2 1.0 stage-grey stage-grey)
            (stage-atom verb "a0" -6.2 -1.0 stage-grey stage-grey)
            (verb "a0-text" (stage-text "7" -6.2 -1.0 0.27))
            (stage-down verb "p1f" -3.4 1.0 -3.4 -1.0 stage-pink)
            (hc-along verb "p1r" -3.4 1.0 -0.6 stage-pink)
            (stage-down verb "p2f" -0.6 1.0 -0.6 -1.0 stage-pink)
            (hc-along verb "p2r" -0.6 1.0 2.2 stage-pink)
            (stage-down verb "p3f" 2.2 1.0 2.2 -1.0 stage-pink)
            (verb "p3-nil" (Figure stroke (Figure line 2.65 0.55 3.55 1.45) stage-grey 0.05))
            (stage-down verb "p0f" -6.2 1.0 -6.2 -1.0 stage-grey)
            (hc-along verb "p0r" -6.2 1.0 -3.4 stage-grey)))))

(def hc-field
  (fn (_ verb)
    (stage-all
      (list (verb "field" (stage-cell -3.4 2.9 0.9 stage-blue))
            (verb "field-name" (stage-text "field" -2.2 2.9 0.2))
            (verb "field-dot" (stage-dot -3.4 2.9 stage-pink))
            (verb "field-to" (stage-arrow -3.4 2.9 -4.03 1.45 stage-pink))))))

; Every name the list, its field and its chain are drawn under.
(def hc-names
  (List append
    (list "field" "field-name" "field-dot" "field-to" "a3-dot" "a3-to" "a3-text" "p3-nil" "a1-text" "a2-text" "a0-text")
    (List fold (fn (_ acc p) (List append acc (List map (fn (_ s) (Str8 append p s)) (list "s0" "s1" "s2" "f" "r"))))
      () (list "p0" "p1" "p2" "p3"))
    (List fold (fn (_ acc a) (List append acc (List map (fn (_ s) (Str8 append a s)) (list "s0" "s1" "s2" "d"))))
      () (list "a0" "a1" "a2" "a3"))
    (List fold (fn (_ acc p) (List append acc (List map (fn (_ s) (Str8 append p s)) (list "-dot" "-to" "-0" "-1" "-2" "-3"))))
      () (list "p0f" "p1f" "p2f" "p3f" "p0r" "p1r" "p2r" "c0" "c1" "c2" "c3" "c4" "c5" "c6" "c7" "c8"))
    (list "a3-nil" "bs0" "bs1" "bs2" "bd" "b-text")))

(def hc-clear (stage-all (List map stage-out hc-names)))

; --- The beats -------------------------------------------------------------
;
; Objects made on the row y 0.3 stand at x = -2.6, 0 and 2.6, the newest
; first; the base at -5.2.

(def hc-row 0.3)

(def hc-part1
  (list
    ; 1: refresher, episode 3 left a pair nothing points at.
    (stage-beat 1.5)
    (stage-beat 0.8 (stage-say "last time: a pair nothing points at") (hc-list stage-in) (hc-field stage-in))
    (stage-beat 1.4)
    (stage-beat 0.6 (stage-say "something else has to find it"))
    (stage-beat 1.6)))
(Heap collect)

(def hc-part2
  (list
    ; 2: the header's first unit.
    (stage-beat 0.6 hc-clear (stage-say "one pair's header, drawn wide")
             (stage-pair stage-in "w" 1.0 0.5 stage-gold stage-blue))
    (stage-beat 0.9 (stage-to "ws0" (stage-cell -1.7 0.5 0.9 stage-gold))
             (stage-to "ws1" (stage-cell -0.8 0.5 0.9 stage-gold))
             (stage-to "ws2" (stage-cell 0.1 0.5 0.9 stage-gold)))
    (stage-beat 0.5 (stage-in "w-heap" (stage-text "heap" -1.7 1.2 0.18))
             (stage-in "w-type" (stage-text "type" -0.8 1.2 0.18))
             (stage-in "w-flags" (stage-text "flags" 0.1 1.2 0.18)))
    (stage-beat 0.6 (stage-say "type and flags we have seen")
             (stage-to "ws1" (stage-cell -0.8 0.5 0.9 stage-grey))
             (stage-to "ws2" (stage-cell 0.1 0.5 0.9 stage-grey)))
    (stage-beat 0.6 (stage-say "the first unit: heap") (stage-to "ws0" (stage-cell -1.7 0.5 0.9 stage-pink)))
    (stage-beat 0.8)
    (stage-beat 0.5 (stage-in "w-what" (stage-text "a link to the next object" -0.8 -0.3 0.18)))
    (stage-beat 1.6)
    (stage-beat 0.6 (stage-out "ws0") (stage-out "ws1") (stage-out "ws2") (stage-out "wf") (stage-out "wr")
             (stage-out "w-heap") (stage-out "w-type") (stage-out "w-flags") (stage-out "w-what"))))
(Heap collect)

(def hc-part3
  (list
    ; 3: making an object links it in front of the base's chain.
    (stage-beat 0.8 (stage-say "the base: where its chain starts")
             (stage-atom stage-in "base" -5.2 hc-row stage-gold stage-blue)
             (stage-in "base-text" (stage-text "base" -5.2 hc-row 0.17))
             (stage-in "base-nil" (hc-nil -5.2 hc-row)))
    (stage-beat 1.0)
    (stage-beat 0.8 (stage-say "an object is made")
             (stage-atom (fn (_ name fig) (stage-from name fig 3)) "A" -2.6 hc-row stage-gold stage-blue)
             (stage-from "A-text" (stage-text "1" -2.6 hc-row 0.27) 3))
    (stage-beat 0.8 (stage-say "its heap takes the base's: nil") (stage-in "A-nil" (hc-nil -2.6 hc-row)))
    (stage-beat 0.6)
    (stage-beat 0.8 (stage-say "then the base's points at it") (stage-out "base-nil")
             (hc-link stage-draw "base-l" -5.2 -2.6 hc-row))
    (stage-beat 1.4)))
(Heap collect)

; The base, then objects at the row's slots: OBJS are (NAME TEXT) newest
; first, all atoms but a pair named C.  The made object slides in at the
; first slot; the others move along by one.
(def hc-slots (list -2.6 0.0 2.6))

(def hc-move
  (fn (_ name text x)
    (stage-all
      (list (if (str=? name "C")
              (stage-pair stage-to name x hc-row stage-gold stage-blue)
              (stage-atom stage-to name x hc-row stage-gold stage-blue))
            (stage-to (Str8 append name "-text") (stage-text text x hc-row 0.27))))))

(def hc-part4
  (list
    ; 4: two more, the same two stores each.
    (stage-beat 0.8 (stage-say "another: what is made goes in front")
             (hc-move "A" "1" 0.0) (stage-to "A-nil" (hc-nil 0.0 hc-row))
             (hc-link stage-to "base-l" -5.2 0.0 hc-row))
    (stage-beat 0.8 (stage-atom (fn (_ name fig) (stage-from name fig 3)) "B" -2.6 hc-row stage-gold stage-blue)
             (stage-from "B-text" (stage-text "2" -2.6 hc-row 0.27) 3))
    (stage-beat 0.8 (hc-link stage-draw "B-l" -2.6 0.0 hc-row))
    (stage-beat 0.8 (hc-link stage-to "base-l" -5.2 -2.6 hc-row))
    (stage-beat 0.6 (stage-say "the same move as push"))
    (stage-beat 1.2)
    (stage-beat 0.8 (stage-say "and a pair")
             (hc-move "A" "1" 2.6) (stage-to "A-nil" (hc-nil 2.6 hc-row))
             (hc-move "B" "2" 0.0) (hc-link stage-to "B-l" 0.0 2.6 hc-row)
             (hc-link stage-to "base-l" -5.2 0.0 hc-row))
    (stage-beat 0.8 (stage-pair (fn (_ name fig) (stage-from name fig 3)) "C" -2.6 hc-row stage-gold stage-blue))
    (stage-beat 0.6 (hc-link stage-draw "C-l" -2.6 0.0 hc-row))
    (stage-beat 0.6 (hc-link stage-to "base-l" -5.2 -2.6 hc-row))
    (stage-beat 0.6 (stage-say "the heap chain: newest first"))
    (stage-beat 1.6)))
(Heap collect)

(def hc-part5
  (list
    ; 5: the data's pointers are another set.
    (stage-beat 0.8 (stage-say "the pair's data points one way")
             (hc-under stage-draw "Cf" -2.6 2.6 hc-row -1.1)
             (hc-under stage-draw "Cr" -1.7 0.0 hc-row -0.6))
    (stage-beat 1.2)
    (stage-beat 0.6 (stage-say "the chain another"))
    (stage-beat 2.0)
    (stage-beat 0.6
             (stage-all
               (List map stage-out
                 (List append
                   (list "base-text" "A-text" "B-text" "A-nil")
                   (List fold (fn (_ acc o) (List append acc (List map (fn (_ s) (Str8 append o s)) (list "s0" "s1" "s2" "d" "f" "r"))))
                     () (list "base" "A" "B" "C"))
                   (List fold (fn (_ acc p) (List append acc (List map (fn (_ s) (Str8 append p s)) (list "-dot" "-to" "-0" "-1" "-2"))))
                     () (list "base-l" "B-l" "C-l" "Cf" "Cr"))))))))
(Heap collect)

; Episode 3's objects as made back to front, the way a list is built: a3
; p3 a2 p2 a1 p1 a0 p0.  Newest first, the chain from the base at -6.2,
; 2.9 runs p0 a0 p1 a1 p2 a2 p3 a3.  A pair's link goes straight down to
; its atom; an atom's goes under the row, up between the columns and over
; onto the next pair.
(def hc-pair-to-atom
  (fn (_ verb n x)
    (hc-path verb n (list (list (f-sub x 0.75) 1.0) (list (f-sub x 0.75) -0.55)) stage-grey)))

(def hc-atom-to-pair
  (fn (_ verb n x)
    ((fn (_ nx)
       (hc-path verb n
         (list (list (f-sub x 0.75) -1.0) (list (f-sub x 0.75) -1.85) (list (f-sub nx 1.05) -1.85)
               (list (f-sub nx 1.05) 1.9) (list (f-sub nx 0.75) 1.9) (list (f-sub nx 0.75) 1.45))
         stage-grey))
     (f-add x 2.8))))

(def hc-part6
  (list
    ; 6: episode 3's objects are all on the chain, the grey pair too.
    (stage-beat 0.8 (stage-say "episode 3's objects, and their base") (hc-list stage-in)
             (stage-atom stage-in "b" -6.2 2.9 stage-gold stage-blue)
             (stage-in "b-text" (stage-text "base" -6.2 2.9 0.17)))
    (stage-beat 1.0)
    (stage-beat 0.6 (stage-say "made back to front, as a list is")
             (hc-path stage-draw "c0" (list (list -6.95 2.9) (list -6.95 1.45)) stage-grey))
    (stage-beat 0.5 (hc-pair-to-atom stage-draw "c1" -6.2))
    (stage-beat 0.7 (hc-atom-to-pair stage-draw "c2" -6.2))
    (stage-beat 0.5 (hc-pair-to-atom stage-draw "c3" -3.4))
    (stage-beat 0.7 (hc-atom-to-pair stage-draw "c4" -3.4))
    (stage-beat 0.5 (hc-pair-to-atom stage-draw "c5" -0.6))
    (stage-beat 0.7 (hc-atom-to-pair stage-draw "c6" -0.6))
    (stage-beat 0.5 (hc-pair-to-atom stage-draw "c7" 2.2))
    (stage-beat 0.5 (stage-in "a3-nil" (hc-nil 2.2 -1.0)))
    (stage-beat 0.6 (stage-say "the grey pair is on the chain too"))
    (stage-beat 1.8)))
(Heap collect)

(def hc-mark (fn (_ x y) (stage-to "mark" (Figure stroke (Figure shift (Figure square 1.0) x y) stage-pink 0.09))))

(def hc-part7
  (list
    ; 7: a walk of the chain reaches every object.
    (stage-beat 0.5 (stage-say "a walk along the chain") (hc-mark -6.2 2.9))
    (stage-beat 0.6 (hc-mark -6.2 1.0))
    (stage-beat 0.6 (stage-say "reaches the grey pair"))
    (stage-beat 0.5 (hc-mark -6.2 -1.0))
    (stage-beat 0.5 (hc-mark -3.4 1.0))
    (stage-beat 0.5 (hc-mark -3.4 -1.0))
    (stage-beat 0.5 (hc-mark -0.6 1.0))
    (stage-beat 0.5 (hc-mark -0.6 -1.0))
    (stage-beat 0.5 (hc-mark 2.2 1.0))
    (stage-beat 0.5 (hc-mark 2.2 -1.0))
    (stage-beat 0.6 (stage-say "and every object, reached or not") (stage-out "mark"))
    (stage-beat 1.6)))
(Heap collect)

(def hc-part8
  (list
    ; 8: an object made without a base is on no chain.
    (stage-beat 0.8 (stage-say "made without a base: on no chain")
             (stage-atom stage-in "o" 5.6 1.0 stage-gold stage-blue)
             (stage-in "o-text" (stage-text "5" 5.6 1.0 0.27))
             (stage-in "o-nil" (hc-nil 5.6 1.0))
             (stage-in "o-label" (stage-text "made without a base" 5.4 0.2 0.15)))
    (stage-beat 1.8)))
(Heap collect)

(def hc-part9
  (list
    ; 9: the chain starts at the base; the base is next.
    (stage-beat 0.6 (stage-say "the chain starts at the base") (stage-out "o-label")
             (stage-to "bd" (stage-cell -6.2 2.9 0.9 stage-pink)))
    (stage-beat 0.6 (stage-to "bd" (stage-cell -6.2 2.9 0.9 stage-blue)))
    (stage-beat 0.6 (stage-to "bd" (stage-cell -6.2 2.9 0.9 stage-pink)))
    (stage-beat 0.6 (stage-to "bd" (stage-cell -6.2 2.9 0.9 stage-blue)) (stage-in "next" (stage-text "next" 5.6 2.9 0.24)))
    (stage-beat 3)))
(Heap collect)

; A part is made, then the heap collected, so that making the figures of the
; whole script never holds more than one part of garbage.
(def hc-steps
  (List append hc-part1 hc-part2 hc-part3 hc-part4 hc-part5 hc-part6 hc-part7 hc-part8 hc-part9))

; With no window, the last frame drawn 160 by 90: how many figures it holds,
; and a pixel inside the base's data cell, above its name.
(stage-main "the heap chain" hc-steps
  (fn (_ figures)
    (do (display "figures ")
        (write (List length figures))
        (newline)
        (display "base ")
        (write (Canvas pixel (Scene frame figures () 1 160 90) 7 10))
        (newline))))
