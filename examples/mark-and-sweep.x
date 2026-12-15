; mark-and-sweep.x -- How x frees what nothing reaches: a mark that follows
; the data, then a sweep that follows the chain (gfx/figure, gfx/scene)
;
; Usage:
;   x -f examples/mark-and-sweep.x
;       draws the last frame and prints how many figures it holds and one
;       pixel of it
;
;   SCENES=web x -f examples/mark-and-sweep.x
;       plays it in a browser; the page's address is printed on stderr
;
;   SCENES=sdl x -f examples/mark-and-sweep.x
;       plays it in a window, on a host with SDL3
;
; What it shows is x-expr's include/x-heap.h and src/x-heap.c: the walk
; x_heap_tree_mark makes of a pair tree, and the walk x_heap_sweep makes of
; the heap chain; and include/x-obj.h's mark bit.

(include-once "./stage.x")

; --- Where things stand ----------------------------------------------------
;
; Episode 5's row along y 0.3, newest first after the base: the base at
; -4.6, P the popped pair at -2.0, the pair C at 0.6, the atoms B 2 and A 1
; at 3.2 and 5.8.  The base's tree under it along y -2.3, drawn at ms-k:
; the root at -6.3 and its four sections.

(def ms-row 0.3)
(def ms-k 0.45)
(def ms-ty -2.3)
(def ms-sections (list (list "S1" -5.15) (list "S2" -4.0) (list "S3" -2.85) (list "S4" -1.7)))

; The colour of a mark: a dot on an object's flags box.
(def ms-white (list 240 240 240))
(def ms-dim (list 60 60 60))

(def ms-nth (fn (_ k l) (List ref k l)))

; The objects the walks visit: (NAME X Y K).
(def ms-tree (pair (list "R" -6.3 ms-ty ms-k) (List map (fn (_ s) (list (first s) (ms-nth 1 s) ms-ty ms-k)) ms-sections)))

; Bit 9 of NAME's flags set: a dot on its flags box.  Or cleared.
(def ms-mark-on
  (fn (_ o)
    ((fn (_ x y k)
       (stage-in (Str8 append (first o) "-m") (Figure shift (Figure fill (Figure circle (f-mul 0.09 k)) ms-white) (f-sub x (f-mul 0.51 k)) y)))
     (ms-nth 1 o) (ms-nth 2 o) (ms-nth 3 o))))
(def ms-mark-off (fn (_ o) (stage-out (Str8 append (first o) "-m"))))

; The walker, a ring about the first data cell of O.
(def ms-walk
  (fn (_ name o) (stage-to name (stage-ring (ms-nth 1 o) (ms-nth 2 o) (f-mul 1.1 (ms-nth 3 o))))))

(def ms-R (list "R" -6.3 ms-ty ms-k))
(def ms-P (list "P" -2.0 ms-row 1.0))
(def ms-C (list "C" 0.6 ms-row 1.0))
(def ms-B (list "B" 3.2 ms-row 1.0))
(def ms-A (list "A" 5.8 ms-row 1.0))

; --- The heap --------------------------------------------------------------

; The chain's links in COLOUR: C -> B -> A -> the tree's nodes, then with
; P in front, base -> P -> C and the rest.
(def ms-chain-rest
  (fn (_ verb colour)
    (stage-all
      (list (stage-link verb "C-l" 0.6 3.2 ms-row colour)
            (stage-link verb "B-l" 3.2 5.8 ms-row colour)
            (stage-path verb "A-l" (list (list 5.05 ms-row) (list 5.05 1.3) (list 6.6 1.3) (list 6.6 -1.55)) colour)))))

(def ms-chain
  (fn (_ verb colour)
    (stage-all
      (list (stage-link verb "base-l" -4.6 -2.0 ms-row colour)
            (stage-link verb "P-l" -2.0 0.6 ms-row colour)
            (ms-chain-rest verb colour)))))

; The data's pointers, in COLOUR: the base's datum to the root, env+ctrl to
; C, C's first to A and its rest to B; P's rest into the tree, always grey.
(def ms-data
  (fn (_ verb colour)
    (stage-all
      (list (stage-path verb "bd" (list (list -4.6 0.0) (list -4.6 -1.4) (list -6.58 -1.4) (list -6.58 -2.1)) colour)
            (stage-path verb "env" (list (list -6.3 ms-ty) (list -6.3 -2.85) (list -0.03 -2.85) (list -0.03 -0.15)) colour)
            (stage-under verb "Cf" 0.6 5.8 ms-row -1.1 colour)
            (stage-under verb "Cr" 1.5 3.2 ms-row -0.6 colour)))))

(def ms-tree-draw
  (fn (_ verb)
    (stage-all
      (List append
        (list (stage-kpair verb "R" -6.3 ms-ty ms-k stage-gold stage-blue)
              (stage-kflags verb "R" -6.3 ms-ty ms-k stage-pink)
              (stage-kalong verb "Ra" -6.3 ms-ty -5.15 ms-k stage-pink))
        (List map
          (fn (_ s)
            (stage-all (list (stage-kpair verb (first s) (ms-nth 1 s) ms-ty ms-k stage-gold stage-blue)
                             (stage-kflags verb (first s) (ms-nth 1 s) ms-ty ms-k stage-pink))))
          ms-sections)
        (list (stage-kalong verb "S1a" -5.15 ms-ty -4.0 ms-k stage-pink)
              (stage-kalong verb "S2a" -4.0 ms-ty -2.85 ms-k stage-pink)
              (stage-kalong verb "S3a" -2.85 ms-ty -1.7 ms-k stage-pink)
              (stage-knil verb "S4-nil" -1.295 ms-ty ms-k))))))

(def ms-heap
  (fn (_ verb)
    (stage-all
      (list (ms-tree-draw verb)
            (stage-atom verb "base" -4.6 ms-row stage-gold stage-blue)
            (verb "base-text" (stage-text "base" -4.6 0.25 0.15))
            (stage-pair verb "C" 0.6 ms-row stage-gold stage-blue)
            (stage-atom verb "B" 3.2 ms-row stage-gold stage-blue)
            (verb "B-text" (stage-text "2" 3.2 ms-row 0.27))
            (stage-atom verb "A" 5.8 ms-row stage-gold stage-blue)
            (verb "A-text" (stage-text "1" 5.8 ms-row 0.27))
            (verb "A-to-label" (stage-text "the tree's nodes" 6.0 -1.85 0.12))
            (stage-link verb "base-l" -4.6 0.6 ms-row stage-grey)
            (ms-chain-rest verb stage-grey)
            (ms-data verb stage-pink)))))

; P, grey: its first holds 3, its rest points into the tree; on the chain
; in front of C.
(def ms-popped
  (fn (_ verb)
    (stage-all
      (list (stage-pair verb "P" -2.0 ms-row stage-grey stage-grey)
            (stage-link verb "P-l" -2.0 0.6 ms-row stage-grey)
            (verb "P-text" (stage-text "3" -2.0 ms-row 0.27))
            (stage-path verb "Pr" (list (list -1.1 ms-row) (list -1.1 -1.6) (list -5.43 -1.6) (list -5.43 -2.1)) stage-grey)))))

; --- The beats -------------------------------------------------------------

(def ms-part1
  (list
    ; 1: refresher, a pair left on the chain.
    (stage-beat 1.5)
    (stage-beat 0.8 (stage-say "a heap: the base, its tree, a list") (ms-heap stage-in))
    (stage-beat 1.6)
    (stage-beat 0.8 (stage-say "and the pair a pop left behind") (ms-popped stage-in)
             (stage-link stage-to "base-l" -4.6 -2.0 ms-row stage-grey))
    (stage-beat 1.2)
    (stage-beat 0.6 (stage-say "on the chain, but on no data path"))
    (stage-beat 1.4)
    (stage-beat 0.6 (stage-say "what frees it?"))
    (stage-beat 1.4)))
(Heap collect)

(def ms-part2
  (list
    ; 2: two sets of pointers, two walks.
    (stage-beat 0.7 (stage-say "mark follows the data's pointers") (ms-chain stage-to ms-dim))
    (stage-beat 1.8)
    (stage-beat 0.7 (stage-say "sweep follows the chain") (ms-chain stage-to stage-grey) (ms-data stage-to ms-dim))
    (stage-beat 1.8)
    (stage-beat 0.6 (ms-data stage-to stage-pink))))
(Heap collect)

; Episode 4's flag row, bits 9 down to 0, each 0.5 across along y 2.8.
(def ms-bits (list 9 8 7 6 5 4 3 2 1 0))
(def ms-bit-xs (list 6.5 6.0 5.5 5.0 4.5 4.0 3.5 3.0 2.5 2.0))
(def ms-bit
  (fn (_ verb i fill)
    (verb (Str8 append "bit" (List ref i stage-digits))
          (Figure fill (Figure stroke (Figure shift (Figure square 0.44) (List ref i ms-bit-xs) 2.8) stage-gold 0.04) fill))))

(def ms-part3
  (list
    ; 3: MARK is the bit beside SHARED.
    (stage-beat 0.8 (stage-say "C's flags, bit by bit")
             (stage-all (List map (fn (_ i) (ms-bit stage-in i stage-dark)) ms-bits))
             (stage-in "bits-9" (stage-text "9" 2.0 2.35 0.13)) (stage-in "bits-8" (stage-text "8" 2.5 2.35 0.13))
             (stage-in "bits-0" (stage-text "0" 6.5 2.35 0.13)))
    (stage-beat 0.6 (stage-in "SHARED" (stage-text "SHARED" 3.0 3.4 0.14)) (ms-bit stage-to 8 stage-pink))
    (stage-beat 0.6 (stage-say "bit 8 is SHARED, bit 9 MARK: 0x200")
             (stage-in "MARK" (stage-text "MARK" 1.1 3.4 0.14)) (ms-bit stage-to 9 ms-white))
    (stage-beat 2.5)
    (stage-beat 1.5 (stage-say "mark sets bit 9; sweep clears it")
             (stage-gone (List append (List map (fn (_ i) (Str8 append "bit" (List ref i stage-digits))) ms-bits)
                           (list "bits-9" "bits-8" "bits-0" "SHARED" "MARK"))))))
(Heap collect)

(def ms-part4
  (list
    ; 4 and 5: mark walks the data from the root, setting bit 9.
    (stage-beat 0.6 (stage-say "mark: from the root, set bit 9") (ms-walk "walk" ms-R))
    (stage-beat 0.5 (ms-mark-on ms-R))
    (stage-beat 0.6 (stage-say "a pair: its first, depth first ..."))
    (stage-beat 0.7 (ms-walk "walk" ms-C))
    (stage-beat 0.5 (ms-mark-on ms-C))
    (stage-beat 0.7 (ms-walk "walk" ms-A))
    (stage-beat 0.5 (ms-mark-on ms-A))
    (stage-beat 0.7 (stage-say "an atom: marked, and no further"))
    (stage-beat 0.7 (stage-say "the engine's hook can say what it holds"))
    (stage-beat 0.7 (stage-say "... then its rest, by the loop") (ms-walk "walk" ms-B))
    (stage-beat 0.5 (ms-mark-on ms-B))
    (stage-beat 0.8 (stage-say "back to the root's rest"))
    (stage-beat 0.4 (ms-walk "walk" (ms-nth 1 ms-tree)))
    (stage-beat 0.3 (ms-mark-on (ms-nth 1 ms-tree)))
    (stage-beat 0.4 (ms-walk "walk" (ms-nth 2 ms-tree)))
    (stage-beat 0.3 (ms-mark-on (ms-nth 2 ms-tree)))
    (stage-beat 0.4 (ms-walk "walk" (ms-nth 3 ms-tree)))
    (stage-beat 0.3 (ms-mark-on (ms-nth 3 ms-tree)))
    (stage-beat 0.4 (ms-walk "walk" (ms-nth 4 ms-tree)))
    (stage-beat 0.3 (ms-mark-on (ms-nth 4 ms-tree)))
    (stage-beat 0.7 (stage-say "anything already marked stops the walk"))
    (stage-beat 1.4)
    (stage-beat 0.5 (stage-out "walk"))))
(Heap collect)

(def ms-part7
  (list
    ; 7: P was never marked.
    (stage-beat 0.6 (stage-say "P is on no data path: never marked") (ms-walk "ring" ms-P))
    (stage-beat 0.5 (stage-out "ring"))
    (stage-beat 0.5 (ms-walk "ring" ms-P))
    (stage-beat 0.5 (stage-out "ring"))
    (stage-beat 1.0)))
(Heap collect)

; Every name P is drawn under.
(def ms-P-names
  (List append (stage-pair-names "P") (stage-ptr-names "Pr") (stage-ptr-names "P-l") (list "P-text")))

(def ms-part8
  (list
    ; 8 and 9: sweep walks the chain, newest first.
    (stage-beat 0.6 (stage-say "sweep: from the base, along the chain") (ms-walk "walk" ms-P))
    (stage-beat 0.8 (stage-say "not marked, not SHARED: freed"))
    (stage-beat 0.7 (stage-say "the free hook runs first, then it goes"))
    (stage-beat 0.8 (stage-link stage-to "base-l" -4.6 0.6 ms-row stage-grey) (stage-gone ms-P-names))
    (stage-beat 1.0)
    (stage-beat 0.7 (stage-say "marked: kept, and its mark cleared") (ms-walk "walk" ms-C))
    (stage-beat 0.5 (ms-mark-off ms-C))
    (stage-beat 0.5 (ms-walk "walk" ms-B))
    (stage-beat 0.4 (ms-mark-off ms-B))
    (stage-beat 0.5 (ms-walk "walk" ms-A))
    (stage-beat 0.4 (ms-mark-off ms-A))
    (stage-beat 0.7 (stage-say "then the tree's nodes: SHARED, kept")
             (stage-to "walk" (Figure stroke (Figure shift (Figure square 0.5) 6.6 -1.4) stage-pink 0.08)))
    (stage-beat 0.6 (stage-all (List map ms-mark-off ms-tree)))
    (stage-beat 0.5 (stage-out "walk"))))
(Heap collect)

(def ms-part10
  (list
    ; 10: what is left is what the roots reach.
    (stage-beat 0.7 (stage-say "left: what the roots reach, marks clear"))
    (stage-beat 1.4)
    (stage-beat 0.6 (stage-say "ready to be marked again"))
    (stage-beat 3)))
(Heap collect)

; A part is made, then the heap collected, so that making the figures of the
; whole script never holds more than one part of garbage.
(def ms-steps (List append ms-part1 ms-part2 ms-part3 ms-part4 ms-part7 ms-part8 ms-part10))

; With no window, the last frame drawn 160 by 90: how many figures it holds,
; and a pixel inside the base's data cell, above its name.
(stage-main "mark and sweep" ms-steps
  (fn (_ figures)
    (do (display "figures ")
        (write (List length figures))
        (newline)
        (display "base ")
        (write (Canvas pixel (Scene frame figures () 1 160 90) 27 39))
        (newline))))
