; base-tree.x -- What the base holds: an atom whose datum is a tree of pairs,
; its leaves fields that work as stacks (gfx/figure, gfx/scene)
;
; Usage:
;   x -f examples/base-tree.x
;       draws the last frame and prints how many figures it holds and one
;       pixel of it
;
;   SCENES=web x -f examples/base-tree.x
;       plays it in a browser; the page's address is printed on stderr
;
;   SCENES=sdl x -f examples/base-tree.x
;       plays it in a window, on a host with SDL3
;
; What it shows is x-expr's include/x-base.h and src/x-base.c: the tree
; x_base_make builds, its field accessors and the field cell; and
; src/x-obj.c's x_obj_push_field and x_obj_pop_field.

(include-once "./stage.x")
(import x/num/float f-mul)

; --- Objects at a scale ----------------------------------------------------
;
; As stage-pair and stage-atom draw them, K times the size: a strip of
; three narrow boxes, then data cells 0.9 K across.  X is the middle of the
; first data cell.  The tree's top row is drawn at 1, what hangs under it at
; bt-k.

(def bt-k 0.62)

(def bt-box
  (fn (_ x y k a b colour)
    (stage-box (f-sub x (f-mul k a)) (f-sub y (f-mul k 0.45)) (f-sub x (f-mul k b)) (f-add y (f-mul k 0.45)) colour)))

(def bt-strip
  (fn (_ verb n x y k colour)
    (stage-all (list (verb (Str8 append n "s0") (bt-box x y k 0.81 0.69 colour))
                     (verb (Str8 append n "s1") (bt-box x y k 0.69 0.57 colour))
                     (verb (Str8 append n "s2") (bt-box x y k 0.57 0.45 colour))))))

; The flags box of the object at X Y, filled with COLOUR.
(def bt-flags
  (fn (_ verb n x y k colour)
    ((fn (_ x0 x1 y0 y1)
       (verb (Str8 append n "s2")
             (Figure fill (Figure stroke (Figure polygon (list (list x1 y1) (list x0 y1) (list x0 y0) (list x1 y0))) colour 0.05)
                          colour)))
     (f-sub x (f-mul k 0.57)) (f-sub x (f-mul k 0.45)) (f-sub y (f-mul k 0.45)) (f-add y (f-mul k 0.45)))))

(def bt-cell (fn (_ x y k colour) (stage-cell x y (f-mul 0.9 k) colour)))

(def bt-pair
  (fn (_ verb n x y k head data)
    (stage-all (list (bt-strip verb n x y k head)
                     (verb (Str8 append n "f") (bt-cell x y k data))
                     (verb (Str8 append n "r") (bt-cell (f-add x (f-mul 0.9 k)) y k data))))))

(def bt-atom
  (fn (_ verb n x y k head data)
    (stage-all (list (bt-strip verb n x y k head) (verb (Str8 append n "d") (bt-cell x y k data))))))

; nil in the cell about X Y: a slash from its lower left to its upper right.
(def bt-nil
  (fn (_ verb name x y k)
    (verb name
      (Figure stroke (Figure line (f-sub x (f-mul 0.45 k)) (f-sub y (f-mul 0.45 k)) (f-add x (f-mul 0.45 k)) (f-add y (f-mul 0.45 k)))
                     stage-grey 0.05))))

(def bt-value (fn (_ verb name text x y k) (verb name (stage-text text x y (f-mul 0.27 k)))))

; The pointer out of the cell at X Y onto the top of the strip of the object
; at AX AY, drawn at K.
(def bt-down
  (fn (_ verb n x y ax ay k colour)
    (stage-all (list (verb (Str8 append n "-dot") (stage-dot x y colour))
                     (verb (Str8 append n "-to") (stage-arrow x y (f-sub ax (f-mul 0.63 k)) (f-add ay (f-mul 0.45 k)) colour))))))

; The pointer out of the rest cell of the pair at X Y onto the strip of the
; pair at NX on the same line.
(def bt-along
  (fn (_ verb n x y nx k colour)
    (stage-all (list (verb (Str8 append n "-dot") (stage-dot (f-add x (f-mul 0.9 k)) y colour))
                     (verb (Str8 append n "-to") (stage-arrow (f-add x (f-mul 0.9 k)) y (f-sub nx (f-mul 0.81 k)) y colour))))))

; The names a pair, an atom or a pointer is drawn under, and every one of
; NAMES faded out.
(def bt-pair-names (fn (_ n) (List map (fn (_ s) (Str8 append n s)) (list "s0" "s1" "s2" "f" "r"))))
(def bt-ptr-names (fn (_ n) (List map (fn (_ s) (Str8 append n s)) (list "-dot" "-0" "-1" "-2" "-to"))))
(def bt-gone (fn (_ names) (stage-all (List map stage-out names))))

; A ring K across about X Y: a cell's mark.  Drawn over the cell, it leaves
; what is in the cell to be seen.
(def bt-ring (fn (_ x y k) (Figure stroke (Figure shift (Figure square k) x y) stage-pink 0.08)))
(def bt-mark (fn (_ x y k) (stage-to "mark" (bt-ring x y k))))

; Rings about each of CELLS, (NAME X Y K), or rings out.
(def bt-rings-in (fn (_ cells) (stage-all (List map (fn (_ c) (stage-in (first c) (bt-ring (bt-nth 1 c) (bt-nth 2 c) (bt-nth 3 c)))) cells))))
(def bt-rings-out (fn (_ cells) (stage-all (List map (fn (_ c) (stage-out (first c))) cells))))

; --- Where things stand ----------------------------------------------------
;
; The top row, at 1, along y 2.9: the root pair at -5.4 and the four section
; pairs.  The base, under the root, at -5.4 1.4.  The io section's pairs, at
; bt-k: the io pair, the pair of type-alist and the files, the five files
; along y 0.2, their field cells along y -1.

(def bt-top 2.9)
(def bt-files
  (list (list "1" -2.8 "filein" "0") (list "2" -1.2 "fileout" "1") (list "3" 0.4 "fileerr" "2")
        (list "4" 2.0 "write-buf" ()) (list "5" 3.6 "buffer" ())))
(def bt-heap
  (list (list "1" -3.6 "obj-meta-extra" "0") (list "2" -2.0 "mark" ()) (list "3" -0.4 "free" ())
        (list "4" 1.2 "mark-hooks" ()) (list "5" 2.8 "free-hooks" ()) (list "6" 4.4 "mark-roots" ())
        (list "7" 6.0 "root-chain" ())))

(def bt-nth (fn (_ k l) (List ref k l)))

; A list of field slots at bt-k along Y, under prefix P, and their field
; cells along CY: slot P1 ... and cell Pc1 ..., each cell's value as text or
; a slash, its saved values nil.
(def bt-slots
  (fn (_ verb p fields y)
    (stage-all
      (List map
        (fn (_ f)
          ((fn (_ n x)
             (stage-all
               (list (bt-pair verb n x y bt-k stage-gold stage-blue)
                     (verb (Str8 append n "-name") (stage-text (bt-nth 2 f) x (f-add y 0.52) 0.11)))))
           (Str8 append p (first f)) (bt-nth 1 f)))
        fields))))

(def bt-alongs
  (fn (_ verb p fields y)
    (stage-all
      ((fn (self fs)
         (if (null? (rest fs))
           (list (bt-nil verb (Str8 append p (first (first fs)) "-end") (f-add (bt-nth 1 (first fs)) (f-mul 0.9 bt-k)) y bt-k))
           (pair (bt-along verb (Str8 append p (first (first fs)) "a") (bt-nth 1 (first fs)) y (bt-nth 1 (first (rest fs))) bt-k stage-pink)
                 (self (rest fs)))))
       fields))))

(def bt-cells
  (fn (_ verb p fields y cy)
    (stage-all
      (List map
        (fn (_ f)
          ((fn (_ n c x v)
             (stage-all
               (list (bt-down verb (Str8 append n "d") x y x cy bt-k stage-pink)
                     (bt-pair verb c x cy bt-k stage-gold stage-blue)
                     (if (null? v) (bt-nil verb (Str8 append c "-v") x cy bt-k) (bt-value verb (Str8 append c "-v") v x cy bt-k))
                     (bt-nil verb (Str8 append c "-saved") (f-add x (f-mul 0.9 bt-k)) cy bt-k))))
           (Str8 append p (first f)) (Str8 append p "c" (first f)) (bt-nth 1 f) (bt-nth 3 f)))
        fields))))

; Every name the slots, their pointers and cells of prefix P are drawn under.
(def bt-field-names
  (fn (_ p fields)
    (List fold
      (fn (_ acc f)
        ((fn (_ n c)
           (List append acc (bt-pair-names n) (bt-pair-names c)
                 (bt-ptr-names (Str8 append n "d")) (bt-ptr-names (Str8 append n "a"))
                 (list (Str8 append n "-name") (Str8 append n "-end") (Str8 append c "-v") (Str8 append c "-saved"))))
         (Str8 append p (first f)) (Str8 append p "c" (first f))))
      () fields)))

; --- The beats -------------------------------------------------------------

(def bt-row 0.3)

; Episode 5's row: the base, and three objects linked in front of it.
(def bt-link
  (fn (_ verb n x1 x2)
    (stage-path verb n
      (list (list (f-sub x1 0.75) bt-row) (list (f-sub x1 0.75) (f-add bt-row 1.0))
            (list (f-sub x2 0.75) (f-add bt-row 1.0)) (list (f-sub x2 0.75) (f-add bt-row 0.45)))
      stage-grey)))

(def bt-part1
  (list
    ; 1: refresher, the chain starts at the base.
    (stage-beat 1.5)
    (stage-beat 0.8 (stage-say "last time: the chain starts at the base")
             (bt-atom stage-in "base" -5.2 bt-row 1.0 stage-gold stage-blue)
             (stage-in "base-text" (stage-text "base" -5.2 bt-row 0.17))
             (bt-pair stage-in "C" -2.6 bt-row 1.0 stage-gold stage-blue)
             (bt-atom stage-in "B" 0.0 bt-row 1.0 stage-gold stage-blue)
             (stage-in "B-text" (stage-text "2" 0.0 bt-row 0.27))
             (bt-atom stage-in "A" 2.6 bt-row 1.0 stage-gold stage-blue)
             (stage-in "A-text" (stage-text "1" 2.6 bt-row 0.27))
             (stage-in "A-nil" (Figure stroke (Figure line 1.79 -0.15 1.91 0.75) stage-grey 0.04))
             (bt-link stage-in "l0" -5.2 -2.6) (bt-link stage-in "l1" -2.6 0.0) (bt-link stage-in "l2" 0.0 2.6))
    (stage-beat 1.2)
    (stage-beat 0.5 (stage-say "what does the base hold?") (bt-rings-in (list (list "ring" -5.2 bt-row 0.9))))
    (stage-beat 0.5 (bt-rings-out (list (list "ring"))))
    (stage-beat 0.8)
    (stage-beat 0.6
             (bt-gone (List append (bt-pair-names "C") (bt-pair-names "B") (bt-pair-names "A")
                        (list "Bd" "Ad" "B-text" "A-text" "A-nil")
                        (bt-ptr-names "l0") (bt-ptr-names "l1") (bt-ptr-names "l2"))))
    (stage-beat 0.8 (bt-atom stage-to "base" -5.4 1.4 1.0 stage-gold stage-blue)
             (stage-to "base-text" (stage-text "base" -5.4 1.4 0.17)))))
(Heap collect)

(def bt-part2
  (list
    ; 2: the base's datum points at a pair, the root of a tree.
    (stage-beat 0.8 (stage-say "the base is an atom; its datum points at a pair")
             (bt-pair stage-in "R" -5.4 bt-top 1.0 stage-gold stage-blue)
             (stage-in "bp-dot" (stage-dot -5.4 1.4 stage-pink))
             (stage-draw "bp-to" (stage-arrow -5.4 1.4 -6.03 2.45 stage-pink)))
    (stage-beat 0.6 (stage-say "the root of a tree"))
    (stage-beat 1.2)))
(Heap collect)

(def bt-part3
  (list
    ; 3: one half empty, the other a list of sections.
    (stage-beat 0.6 (stage-say "its first: empty, for the engine")
             (bt-nil stage-draw "R-nil" -5.4 bt-top 1.0)
             (stage-in "R-label" (stage-text "env+ctrl" -5.4 3.55 0.15)))
    (stage-beat 1.0)
    (stage-beat 0.6 (stage-say "its rest: a list of sections")
             (bt-pair (fn (_ name fig) (stage-from name fig 3)) "S1" -2.8 bt-top 1.0 stage-gold stage-blue)
             (bt-along stage-draw "Ra" -5.4 bt-top -2.8 1.0 stage-pink)
             (stage-in "S1-label" (stage-text "io" -2.8 3.55 0.15)))
    (stage-beat 0.5 (bt-pair (fn (_ name fig) (stage-from name fig 3)) "S2" -0.2 bt-top 1.0 stage-gold stage-blue)
             (bt-along stage-draw "S1a" -2.8 bt-top -0.2 1.0 stage-pink)
             (stage-in "S2-label" (stage-text "profile . hooks" -0.2 3.55 0.15)))
    (stage-beat 0.5 (bt-pair (fn (_ name fig) (stage-from name fig 3)) "S3" 2.4 bt-top 1.0 stage-gold stage-blue)
             (bt-along stage-draw "S2a" -0.2 bt-top 2.4 1.0 stage-pink)
             (stage-in "S3-label" (stage-text "heap" 2.4 3.55 0.15)))
    (stage-beat 0.5 (bt-pair (fn (_ name fig) (stage-from name fig 3)) "S4" 5.0 bt-top 1.0 stage-gold stage-blue)
             (bt-along stage-draw "S3a" 2.4 bt-top 5.0 1.0 stage-pink)
             (stage-in "S4-label" (stage-text "alloc" 5.0 3.55 0.15)))
    (stage-beat 0.5 (bt-nil stage-draw "S4-nil" 5.9 bt-top 1.0) (stage-in "S4-tail" (stage-text "tail" 5.9 2.3 0.13)))
    (stage-beat 1.4)))
(Heap collect)

(def bt-part4
  (list
    ; 4: the io section; its leaves are fields.
    (stage-beat 0.7 (stage-say "the io section opens")
             (bt-down stage-draw "S1f" -2.8 bt-top -2.8 1.3 bt-k stage-pink)
             (bt-pair stage-in "P" -2.8 1.3 bt-k stage-gold stage-blue)
             (bt-nil stage-in "P-nil" -2.24 1.3 bt-k)
             (stage-in "P-label" (stage-text "io-state" -1.25 1.3 0.12)))
    (stage-beat 0.7 (bt-down stage-draw "Pf" -2.8 1.3 -4.4 0.2 bt-k stage-pink)
             (bt-pair stage-in "X" -4.4 0.2 bt-k stage-gold stage-blue)
             (bt-nil stage-in "X-nil" -4.4 0.2 bt-k)
             (stage-in "X-label" (stage-text "type-alist" -4.4 -0.3 0.11)))
    (stage-beat 0.8 (stage-say "and a list of five fields")
             (bt-along stage-draw "Xa" -4.4 0.2 -2.8 bt-k stage-pink)
             (bt-slots stage-in "F" bt-files 0.2) (bt-alongs stage-draw "F" bt-files 0.2))
    (stage-beat 0.8 (stage-say "each a cell: its value, then what is saved") (bt-cells stage-in "F" bt-files 0.2 -1.0))
    (stage-beat 0.6 (stage-say "three hold the file descriptors"))
    (stage-beat 1.6)))
(Heap collect)

(def bt-part5
  (list
    ; 5: a field is a stack: push saves the old value, pop restores it.
    (stage-beat 0.6 (stage-say "push 3 onto fileout"))
    (stage-beat 0.7 (bt-pair stage-to "Fc2" -1.2 -2.3 bt-k stage-gold stage-blue)
             (bt-value stage-to "Fc2-v" "1" -1.2 -2.3 bt-k)
             (bt-nil stage-to "Fc2-saved" -0.64 -2.3 bt-k)
             (bt-down stage-to "F2d" -1.2 0.2 -1.2 -2.3 bt-k stage-pink))
    (stage-beat 0.7 (bt-pair stage-in "N" -1.2 -1.0 bt-k stage-gold stage-blue)
             (bt-value stage-in "N-v" "3" -1.2 -1.0 bt-k)
             (bt-down stage-draw "Nr" -0.64 -1.0 -1.2 -2.3 bt-k stage-pink))
    (stage-beat 0.7 (stage-say "the field reads 3; 1 is saved under it")
             (bt-down stage-to "F2d" -1.2 0.2 -1.2 -1.0 bt-k stage-pink))
    (stage-beat 1.6)
    (stage-beat 0.6 (stage-say "pop: 1 is back"))
    (stage-beat 0.9 (bt-pair stage-to "N" -2.8 -2.3 bt-k stage-grey stage-grey)
             (bt-value stage-to "N-v" "3" -2.8 -2.3 bt-k)
             (bt-down stage-to "Nr" -2.24 -2.3 -1.2 -1.0 bt-k stage-grey)
             (bt-pair stage-to "Fc2" -1.2 -1.0 bt-k stage-gold stage-blue)
             (bt-value stage-to "Fc2-v" "1" -1.2 -1.0 bt-k)
             (bt-nil stage-to "Fc2-saved" -0.64 -1.0 bt-k)
             (bt-down stage-to "F2d" -1.2 0.2 -1.2 -1.0 bt-k stage-pink))
    (stage-beat 0.6 (stage-say "the same push and pop as episode 3's field"))
    (stage-beat 1.6)))
(Heap collect)

; The tree's nodes in view: (NAME X Y K).
(def bt-nodes
  (List append
    (list (list "R" -5.4 bt-top 1.0) (list "S1" -2.8 bt-top 1.0) (list "S2" -0.2 bt-top 1.0) (list "S3" 2.4 bt-top 1.0)
          (list "S4" 5.0 bt-top 1.0) (list "P" -2.8 1.3 bt-k) (list "X" -4.4 0.2 bt-k))
    (List map (fn (_ f) (list (Str8 append "F" (first f)) (bt-nth 1 f) 0.2 bt-k)) bt-files)
    (List map (fn (_ f) (list (Str8 append "Fc" (first f)) (bt-nth 1 f) -1.0 bt-k)) bt-files)))

(def bt-shared
  (fn (_ nodes colour)
    (stage-all (List map (fn (_ n) (bt-flags stage-to (first n) (bt-nth 1 n) (bt-nth 2 n) (bt-nth 3 n) colour)) nodes))))

(def bt-part7
  (list
    ; 7: every node of the tree is SHARED; the popped pair is not.
    (stage-beat 0.8 (stage-say "every node of the tree: flag SHARED") (bt-shared bt-nodes stage-pink)
             (stage-in "shared" (stage-text "pink: SHARED, bit 8" 4.6 -2.3 0.15)))
    (stage-beat 1.2)
    (stage-beat 0.6 (stage-say "the collector always keeps them"))
    (stage-beat 1.2)
    (stage-beat 0.6 (stage-say "the popped pair is not: it is garbage"))
    (stage-beat 1.6)
    (stage-beat 0.5 (stage-out "shared"))))
(Heap collect)

(def bt-path (fn (_ text) (stage-swap "path" (stage-text text 5.6 -1.6 0.3))))

(def bt-part8
  (list
    ; 8: a field is found by a path of firsts and rests.
    (stage-beat 0.6 (stage-say "fileout is found by a path from the root") (bt-mark -5.4 bt-top 1.0))
    (stage-beat 0.6 (bt-mark -4.5 bt-top 1.0) (bt-path "1"))
    (stage-beat 0.6 (bt-mark -2.8 bt-top 1.0) (bt-path "01"))
    (stage-beat 0.6 (bt-mark -2.8 1.3 bt-k) (bt-path "001"))
    (stage-beat 0.6 (bt-mark -3.84 0.2 bt-k) (bt-path "1001"))
    (stage-beat 0.6 (bt-mark -2.24 0.2 bt-k) (bt-path "11001"))
    (stage-beat 0.6 (bt-mark -1.2 0.2 bt-k) (bt-path "011001"))
    (stage-beat 0.6 (stage-say "011001: first of rest of rest of first of first of rest") (bt-mark -1.2 -1.0 bt-k))
    (stage-beat 2.0)
    (stage-beat 0.5 (stage-out "mark") (stage-out "path"))))
(Heap collect)

; The four empty slots: the root's first, the tail, io-state, type-alist.
(def bt-empty
  (list (list "ring1" -5.4 bt-top 0.9) (list "ring2" 5.9 bt-top 0.9)
        (list "ring3" -2.24 1.3 (f-mul 0.9 bt-k)) (list "ring4" -4.4 0.2 (f-mul 0.9 bt-k))))

(def bt-part9a
  (list
    ; 9, first half: four slots left for the layers above.
    (stage-beat 0.6 (stage-say "four slots left empty for the layers above") (bt-rings-in bt-empty))
    (stage-beat 0.6 (bt-rings-out bt-empty))
    (stage-beat 0.6 (bt-rings-in bt-empty))
    (stage-beat 0.6 (bt-rings-out bt-empty))
    (stage-beat 1.2)))
(Heap collect)

; Every name of the io section.
(def bt-io-names
  (List append
    (bt-pair-names "P") (bt-pair-names "X") (bt-pair-names "N")
    (bt-ptr-names "S1f") (bt-ptr-names "Pf") (bt-ptr-names "Xa") (bt-ptr-names "Nr")
    (list "P-nil" "P-label" "X-nil" "X-label" "N-v")
    (bt-field-names "F" bt-files)))

(def bt-part6
  (list
    ; 6: the heap section; obj-meta-extra counts episode 4's extra units.
    (stage-beat 0.7 (stage-say "the heap section opens") (bt-gone bt-io-names))
    (stage-beat 0.8 (stage-path stage-draw "S3f" (list (list 2.4 bt-top) (list 2.4 1.75) (list -3.99 1.75) (list -3.99 0.88)) stage-pink)
             (bt-slots stage-in "H" bt-heap 0.6) (bt-alongs stage-draw "H" bt-heap 0.6))
    (stage-beat 0.8 (stage-say "seven fields: the collector's") (bt-cells stage-in "H" bt-heap 0.6 -0.6))
    (stage-beat 0.6
             (bt-shared
               (List append
                 (List map (fn (_ f) (list (Str8 append "H" (first f)) (bt-nth 1 f) 0.6 bt-k)) bt-heap)
                 (List map (fn (_ f) (list (Str8 append "Hc" (first f)) (bt-nth 1 f) -0.6 bt-k)) bt-heap))
               stage-pink))
    (stage-beat 1.2)
    (stage-beat 0.7 (stage-say "obj-meta-extra: how many extra units")
             (stage-in "m0" (bt-cell -2.4 -2.3 bt-k stage-gold)) (stage-in "m1" (bt-cell -1.84 -2.3 bt-k stage-gold))
             (stage-in "m2" (bt-cell -1.28 -2.3 bt-k stage-gold)) (stage-in "m3" (bt-cell -0.72 -2.3 bt-k stage-blue)))
    (stage-beat 0.8 (bt-value stage-swap "Hc1-v" "1" -3.6 -0.6 bt-k)
             (stage-from "mx" (bt-cell -2.96 -2.3 bt-k stage-gold) -2)
             (stage-in "mx-label" (stage-text "-1" -2.96 -2.78 0.14))
             (stage-draw "mx-to" (stage-arrow -3.6 -0.88 -2.96 -2.02 stage-pink)))
    (stage-beat 0.6 (stage-say "episode 4's META units, counted here"))
    (stage-beat 1.8)))
(Heap collect)

(def bt-part9b
  (list
    ; 9, second half: the collector's fields, the next episode.
    (stage-beat 0.6 (stage-say "the collector uses these: next")
             (bt-rings-in (list (list "ring1" 2.4 bt-top 0.9) (list "ring2" 3.3 bt-top 0.9))))
    (stage-beat 0.6 (bt-rings-out (list (list "ring1") (list "ring2")))
             (stage-in "next" (stage-text "next" 5.4 -2.3 0.24)))
    (stage-beat 3)))
(Heap collect)

; A part is made, then the heap collected, so that making the figures of the
; whole script never holds more than one part of garbage.
(def bt-steps
  (List append bt-part1 bt-part2 bt-part3 bt-part4 bt-part5 bt-part7 bt-part8 bt-part9a bt-part6 bt-part9b))

; With no window, the last frame drawn 160 by 90: how many figures it holds,
; and a pixel inside the base's data cell, above its name.
(stage-main "the base tree" bt-steps
  (fn (_ figures)
    (do (display "figures ")
        (write (List length figures))
        (newline)
        (display "base ")
        (write (Canvas pixel (Scene frame figures () 1 160 90) 16 26))
        (newline))))
