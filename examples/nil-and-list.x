; nil-and-list.x -- How pairs make a sequence and how it ends: nil, the list,
; walking it, and adding to and taking from its front (gfx/figure, gfx/scene)
;
; Usage:
;   x -f examples/nil-and-list.x
;       draws the last frame and prints how many figures it holds and one
;       pixel of it
;
;   SCENES=web x -f examples/nil-and-list.x
;       plays it in a browser; the page's address is printed on stderr
;
;   SCENES=sdl x -f examples/nil-and-list.x
;       plays it in a window, on a host with SDL3
;
; What it shows is x-expr's include/x-obj.h and src/x-obj.c: nil as a NULL
; object pointer, the bit-path accessors, and x_obj_push_field and
; x_obj_pop_field.

(include-once "./stage.x")
(import x/num/float f-add f-sub)

; --- Objects drawn compact -------------------------------------------------
;
; An object is its header, a strip of three narrow boxes, then its data
; cells, each 0.9 across.  X is the middle of the first data cell.  N names
; the object: its figures are N with s0 s1 s2 (the strip), f and r (a pair's
; cells) or d (an atom's).

(def nl-slide (fn (_ name fig) (stage-from name fig 3)))

(def nl-strip
  (fn (_ verb n x y colour)
    (stage-all
      (List map
        (fn (_ c)
          (verb (Str8 append n (first c))
                (stage-box (f-sub x (first (rest c))) (f-sub y 0.45) (f-sub x (first (rest (rest c)))) (f-add y 0.45) colour)))
        (list (list "s0" 0.81 0.69) (list "s1" 0.69 0.57) (list "s2" 0.57 0.45))))))

(def nl-pair
  (fn (_ verb n x y head data)
    (stage-all (list (nl-strip verb n x y head)
                     (verb (Str8 append n "f") (stage-cell x y 0.9 data))
                     (verb (Str8 append n "r") (stage-cell (f-add x 0.9) y 0.9 data))))))

(def nl-atom
  (fn (_ verb n x y head data)
    (stage-all (list (nl-strip verb n x y head) (verb (Str8 append n "d") (stage-cell x y 0.9 data))))))

; The pointer out of the cell at X Y, onto the top of the strip of the
; object at AX AY: its dot and its arrow.
(def nl-down
  (fn (_ verb n x y ax ay colour)
    (stage-all (list (verb (Str8 append n "-dot") (stage-dot x y colour))
                     (verb (Str8 append n "-to") (stage-arrow x y (f-sub ax 0.63) (f-add ay 0.45) colour))))))

; The pointer out of the rest cell of the pair at X Y, onto the strip of
; the pair at NX on the same line.
(def nl-along
  (fn (_ verb n x y nx colour)
    (stage-all (list (verb (Str8 append n "-dot") (stage-dot (f-add x 0.9) y colour))
                     (verb (Str8 append n "-to") (stage-arrow (f-add x 0.9) y (f-sub nx 0.81) y colour))))))

; nil in a cell is a grey stroke from its lower left corner to its upper
; right.

(def nl-mark (fn (_ x y) (stage-to "mark" (Figure stroke (Figure shift (Figure square 0.9) x y) stage-pink 0.09))))

(def nl-path (fn (_ text) (stage-swap "path" (stage-text text 0.0 2.7 0.34))))

; --- The beats -------------------------------------------------------------
;
; The list's pairs stand along y 1, their first cells at x = -3.4, -0.6 and
; 2.2; the pair pushed, at -6.2.  Each pair's atom is under its first cell,
; along y -1.

(def nl-part1
  (list
    ; 1: refresher, a pair's halves point at objects, and at a pair.
    (stage-beat 1.5)
    (stage-beat 0.8 (stage-say "last time: a pair can point at a pair")
             (nl-pair stage-in "p1" -3.4 1.0 stage-gold stage-blue)
             (nl-atom stage-in "a1" -3.4 -1.0 stage-gold stage-blue)
             (stage-in "a1-text" (stage-text "42" -3.4 -1.0 0.27))
             (nl-pair stage-in "p2" -0.6 1.0 stage-gold stage-blue)
             (nl-atom stage-in "a2" -0.6 -1.0 stage-gold stage-blue)
             (stage-in "a2-text" (stage-text "'a'" -0.6 -1.0 0.27)))
    (stage-beat 0.8 (nl-down stage-draw "p1f" -3.4 1.0 -3.4 -1.0 stage-pink)
             (nl-along stage-draw "p1r" -3.4 1.0 -0.6 stage-pink))
    (stage-beat 1.5)))
(Heap collect)

(def nl-part2
  (list
    ; 2: the second pair's first points at an atom; and its rest?
    (stage-beat 0.8 (nl-down stage-draw "p2f" -0.6 1.0 -0.6 -1.0 stage-pink))
    (stage-beat 0.5 (stage-say "and its rest?") (stage-to "p2r" (stage-cell 0.3 1.0 0.9 stage-pink)))
    (stage-beat 1.5)))
(Heap collect)

(def nl-part3
  (list
    ; 3: nil is a pointer to no object.
    (stage-beat 0.6 (stage-in "big" (stage-cell 3.6 1.0 1.4 stage-blue))
             (stage-in "big-tag" (stage-text "p  object" 3.6 -0.1 0.2)))
    (stage-beat 0.8 (stage-say "nil: a pointer to no object")
             (stage-draw "big-to" (stage-arrow 3.6 1.0 6.2 1.0 stage-pink)))
    (stage-beat 1.2)
    (stage-beat 0.5 (stage-out "big-to") (stage-in "big-zero" (stage-text "0" 3.6 1.0 0.4)))
    (stage-beat 1.2)
    (stage-beat 0.6 (stage-say "no header, no data: not an object") (stage-out "big-zero")
             (stage-draw "big-nil" (Figure stroke (Figure line 2.9 0.3 4.3 1.7) stage-grey 0.06)))
    (stage-beat 1.2)
    (stage-beat 0.6 (stage-to "p2r" (stage-cell 0.3 1.0 0.9 stage-blue))
             (stage-draw "p2-nil" (Figure stroke (Figure line -0.15 0.55 0.75 1.45) stage-grey 0.05)))
    (stage-beat 0.6 (stage-out "big") (stage-out "big-tag") (stage-out "big-nil"))
    (stage-beat 0.6)))
(Heap collect)

(def nl-part4
  (list
    ; 4: the type object's empty type unit was nil.
    (stage-beat 0.8 (stage-say "last time: ATOM's own type unit was empty")
             (stage-in "t0" (stage-cell 2.2 2.8 0.9 stage-gold)) (stage-in "t1" (stage-cell 3.1 2.8 0.9 stage-gold))
             (stage-in "t2" (stage-cell 4.0 2.8 0.9 stage-gold)) (stage-in "t3" (stage-cell 4.9 2.8 0.9 stage-blue))
             (stage-in "t-type" (stage-text "type" 3.1 3.5 0.16))
             (stage-in "t-reach" (stage-arrow 4.9 2.8 5.7 2.8 stage-grey))
             (stage-in "t-name" (stage-text "\"ATOM\"" 6.3 2.8 0.18)))
    (stage-beat 1.2)
    (stage-beat 0.6 (stage-say "that was nil")
             (stage-draw "t-nil" (Figure stroke (Figure line 2.65 2.35 3.55 3.25) stage-grey 0.05)))
    (stage-beat 1.5)
    (stage-beat 0.6 (stage-out "t0") (stage-out "t1") (stage-out "t2") (stage-out "t3") (stage-out "t-type")
             (stage-out "t-reach") (stage-out "t-name") (stage-out "t-nil"))))
(Heap collect)

(def nl-part5
  (list
    ; 5: a list is pairs linked by rest, ended by nil.
    (stage-beat 0.8 (stage-say "one more pair")
             (nl-pair nl-slide "p3" 2.2 1.0 stage-gold stage-blue)
             (nl-atom nl-slide "a3" 2.2 -1.0 stage-gold stage-blue)
             (stage-in "a3-dot" (stage-dot 2.2 -1.0 stage-grey))
             (stage-in "a3-to" (stage-arrow 2.2 -1.0 2.2 -1.95 stage-grey))
             (stage-in "a3-text" (stage-text "\"hello\"" 2.2 -2.2 0.2)))
    (stage-beat 0.8 (stage-out "p2-nil") (nl-along stage-draw "p2r" -0.6 1.0 2.2 stage-pink))
    (stage-beat 0.8 (nl-down stage-draw "p3f" 2.2 1.0 2.2 -1.0 stage-pink)
             (stage-draw "p3-nil" (Figure stroke (Figure line 2.65 0.55 3.55 1.45) stage-grey 0.05)))
    (stage-beat 0.5 (stage-say "a list: pairs linked by rest, ended by nil"))
    (stage-beat 2)))
(Heap collect)

(def nl-part6
  (list
    ; 6: walking it is first and rest; the header's names for the paths.
    (stage-beat 0.5 (stage-say "0 is first, 1 is rest") (nl-mark -3.4 1.0))
    (stage-beat 0.6 (nl-mark -3.4 -1.0) (nl-path "0"))
    (stage-beat 1.2)
    (stage-beat 0.5 (nl-mark -2.5 1.0) (stage-out "path"))
    (stage-beat 0.5 (nl-mark -0.6 1.0))
    (stage-beat 0.6 (nl-mark -0.6 -1.0) (nl-path "01"))
    (stage-beat 1.2)
    (stage-beat 0.5 (nl-mark -2.5 1.0) (stage-out "path"))
    (stage-beat 0.5 (nl-mark 0.3 1.0))
    (stage-beat 0.5 (nl-mark 2.2 1.0))
    (stage-beat 0.6 (nl-mark 2.2 -1.0) (nl-path "011"))
    (stage-beat 0.5 (stage-say "011: first of rest of rest"))
    (stage-beat 1.5)
    (stage-beat 0.5 (stage-out "mark") (stage-out "path"))))
(Heap collect)

(def nl-part7
  (list
    ; 7: push makes one pair and moves one pointer.
    (stage-beat 0.8 (stage-say "a field holds the list")
             (stage-in "field" (stage-cell -3.4 2.9 0.9 stage-blue))
             (stage-in "field-name" (stage-text "field" -2.2 2.9 0.2))
             (stage-in "field-dot" (stage-dot -3.4 2.9 stage-pink))
             (stage-draw "field-to" (stage-arrow -3.4 2.9 -4.03 1.45 stage-pink)))
    (stage-beat 1.2)
    (stage-beat 0.8 (stage-say "push: one new pair")
             (nl-pair stage-in "p0" -6.2 1.0 stage-gold stage-blue)
             (nl-atom stage-in "a0" -6.2 -1.0 stage-gold stage-blue)
             (stage-in "a0-text" (stage-text "7" -6.2 -1.0 0.27)))
    (stage-beat 0.8 (nl-down stage-draw "p0f" -6.2 1.0 -6.2 -1.0 stage-pink)
             (nl-along stage-draw "p0r" -6.2 1.0 -3.4 stage-pink))
    (stage-beat 0.9 (stage-say "and one pointer moved")
             (stage-to "field-to" (stage-arrow -3.4 2.9 -6.83 1.45 stage-pink)))
    (stage-beat 1.8)))
(Heap collect)

(def nl-part8
  (list
    ; 8: pop moves one pointer; the pair is not freed.
    (stage-beat 0.9 (stage-say "pop: one pointer moved back")
             (stage-to "field-to" (stage-arrow -3.4 2.9 -4.03 1.45 stage-pink)))
    (stage-beat 1.2)
    (stage-beat 0.8 (stage-say "the pair left behind is not freed")
             (nl-pair stage-to "p0" -6.2 1.0 stage-grey stage-grey)
             (nl-atom stage-to "a0" -6.2 -1.0 stage-grey stage-grey)
             (nl-down stage-to "p0f" -6.2 1.0 -6.2 -1.0 stage-grey)
             (nl-along stage-to "p0r" -6.2 1.0 -3.4 stage-grey))
    (stage-beat 2)))
(Heap collect)

(def nl-part9
  (list
    ; 9: first can point at a pair too.
    (stage-beat 0.8 (stage-say "first can point at a pair too")
             (stage-out "field") (stage-out "field-name") (stage-out "field-dot") (stage-out "field-to")
             (nl-pair nl-slide "q" 4.6 -1.0 stage-gold stage-blue)
             (stage-in "q-nil" (Figure stroke (Figure line 5.05 -1.45 5.95 -0.55) stage-grey 0.05))
             (nl-atom nl-slide "b" 4.6 -2.7 stage-gold stage-blue)
             (stage-in "b-text" (stage-text "9" 4.6 -2.7 0.27)))
    (stage-beat 0.6 (nl-down stage-draw "qf" 4.6 -1.0 4.6 -2.7 stage-pink))
    (stage-beat 1 (stage-to "p3f-to" (stage-arrow 2.2 1.0 3.97 -0.55 stage-pink)))
    (stage-beat 0.5 (stage-say "lists in lists: a tree") (stage-in "next" (stage-text "next" 6.2 2.9 0.24)))
    (stage-beat 3)))
(Heap collect)

; A part is made, then the heap collected, so that making the figures of the
; whole script never holds more than one part of garbage.
(def nl-steps
  (List append nl-part1 nl-part2 nl-part3 nl-part4 nl-part5 nl-part6 nl-part7 nl-part8 nl-part9))

; With no window, the last frame drawn 160 by 90: how many figures it holds,
; and a pixel inside the first pair's first cell.
(stage-main "nil and the list" nl-steps
  (fn (_ figures)
    (do (display "figures ")
        (write (List length figures))
        (newline)
        (display "first ")
        (write (Canvas pixel (Scene frame figures () 1 160 90) 45 30))
        (newline))))
