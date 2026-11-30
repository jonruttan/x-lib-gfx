; flags.x -- What the header's third unit holds: the flags, one integer
; read as bits (gfx/figure, gfx/scene)
;
; Usage:
;   x -f examples/flags.x
;       draws the last frame and prints how many figures it holds and one
;       pixel of it
;
;   SCENES=web x -f examples/flags.x
;       plays it in a browser; the page's address is printed on stderr
;
;   SCENES=sdl x -f examples/flags.x
;       plays it in a window, on a host with SDL3
;
; What it shows is x-expr's include/x-obj.h: the x_obj_flag_t values, the
; flags accessor, and what src/x-obj.c and src/x-heap.c do with OWN, META
; and SHARED.

(include-once "./stage.x")
(import x/num/float f-div)
(import x/core/doors int* int+ int- int= int>>)

; --- The bit row -----------------------------------------------------------
;
; Ten cells along y 0.5, 0.8 across, bit 9 on the left and bit 0 on the
; right.  Bit K's cell is named bK and its value vK.

(def fl-xs (list 3.6 2.8 2.0 1.2 0.4 -0.4 -1.2 -2.0 -2.8 -3.6))

(def fl-x (fn (_ k) (List ref k fl-xs)))

(def fl-digits (list "0" "1" "2" "3" "4" "5" "6" "7" "8" "9"))

(def fl-number (fn (_ k) (List ref k fl-digits)))

(def fl-name (fn (_ prefix k) (Str8 append prefix (fl-number k))))

(def fl-cell (fn (_ k colour) (stage-cell (fl-x k) 0.5 0.8 colour)))

(def fl-digit
  (fn (_ k text colour) (Figure stroke (stage-text text (fl-x k) 0.5 0.3) colour 0.03)))

; Bit K set to TEXT, in COLOUR.
(def fl-set
  (fn (_ k text colour)
    (stage-all (list (stage-to (fl-name "b" k) (fl-cell k (if (str=? text "1") stage-pink stage-blue)))
                     (stage-swap (fl-name "v" k) (fl-digit k text colour))))))

(def fl-on (fn (_ k) (fl-set k "1" stage-pink)))
(def fl-off (fn (_ k) (fl-set k "0" (list 255 255 255))))

; The low four bits holding N, 0 to 15.
(def fl-low
  (fn (_ n)
    (stage-all
      (List map (fn (_ k) (if (int= (int- (int>> n k) (int* 2 (int>> n (int+ k 1)))) 1) (fl-on k) (fl-off k)))
                (list 0 1 2 3)))))

; The row and its numbers drawn in.
(def fl-row
  (stage-all
    (List map
      (fn (_ k)
        (stage-all (list (stage-in (fl-name "b" k) (fl-cell k stage-blue))
                         (stage-in (fl-name "v" k) (fl-digit k "0" (list 255 255 255)))
                         (stage-in (fl-name "n" k) (stage-text (fl-number k) (fl-x k) 1.15 0.16)))))
      (list 0 1 2 3 4 5 6 7 8 9))))

; Bit K's name over its number.
(def fl-label (fn (_ k text) (stage-in (fl-name "l" k) (stage-text text (fl-x k) 1.55 0.13))))

; A bracket under bits HI down to LO, and TEXT under it, as NAME.
(def fl-group
  (fn (_ name hi lo text)
    ((fn (_ x0 x1)
       (stage-all (list (stage-draw name (Figure stroke (Figure line x0 0.0 x1 0.0) stage-grey 0.04))
                        (stage-in (Str8 append name "-text")
                                  (stage-text text (f-div (f-add x0 x1) 2.0) -0.4 0.16)))))
     (f-sub (fl-x hi) 0.4) (f-add (fl-x lo) 0.4))))

; --- The beats -------------------------------------------------------------

(def fl-part1
  (list
    ; 1: refresher, the header is three units; we have used two.
    (stage-beat 1.5)
    (stage-beat 0.8 (stage-say "last time: a pair, drawn small")
             (stage-pair stage-in "p" -1.0 1.5 stage-gold stage-blue)
             (stage-atom stage-in "a" -1.0 -0.5 stage-gold stage-blue)
             (stage-in "a-text" (stage-text "42" -1.0 -0.5 0.27))
             (stage-down stage-draw "pf" -1.0 1.5 -1.0 -0.5 stage-pink))
    (stage-beat 1.2)
    (stage-beat 1.0 (stage-say "its header: three units")
             (stage-to "ps0" (stage-cell -3.7 1.5 0.9 stage-gold))
             (stage-to "ps1" (stage-cell -2.8 1.5 0.9 stage-gold))
             (stage-to "ps2" (stage-cell -1.9 1.5 0.9 stage-gold)))
    (stage-beat 0.5 (stage-in "h-heap" (stage-text "heap" -3.7 2.2 0.18))
             (stage-in "h-type" (stage-text "type" -2.8 2.2 0.18))
             (stage-in "h-flags" (stage-text "flags" -1.9 2.2 0.18)))
    (stage-beat 0.6 (stage-say "we have not used the third") (stage-to "ps2" (stage-cell -1.9 1.5 0.9 stage-pink)))
    (stage-beat 1.4)))
(Heap collect)

(def fl-part2
  (list
    ; 2: the flags unit is one integer, read bit by bit.
    (stage-beat 0.8 (stage-say "flags: one integer")
             (stage-out "ps0") (stage-out "ps1") (stage-out "pf") (stage-out "pr") (stage-out "pf-dot") (stage-out "pf-to")
             (stage-out "as0") (stage-out "as1") (stage-out "as2") (stage-out "ad") (stage-out "a-text")
             (stage-out "h-heap") (stage-out "h-type") (stage-out "h-flags")
             (stage-to "ps2" (stage-cell 0 0.5 1.2 stage-gold))
             (stage-in "tag" (stage-text "i  integer" 0 -0.45 0.2)))
    (stage-beat 1.2)
    (stage-beat 0.8 (stage-say "read as bits") (stage-out "ps2") (stage-out "tag") fl-row)
    (stage-beat 1.2)))
(Heap collect)

(def fl-part3
  (list
    ; 3: the low four bits are the application's.
    (stage-beat 0.6 (stage-say "bits 0 to 3: yours to use") (fl-group "g-attr" 3 0 "attribute 1-4"))
    (stage-beat 0.4 (fl-on 1))
    (stage-beat 0.8)
    (stage-beat 0.4 (fl-off 1))
    (stage-beat 0.8)))
(Heap collect)

(def fl-part4
  (list
    ; 4: bit 4 makes the low four a simple type, how to read the datum.
    (stage-beat 0.6 (stage-say "bit 4: the low four name a reading") (fl-label 4 "SIMPLE") (fl-on 4)
             (stage-atom stage-in "s" 5.6 -1.7 stage-gold stage-blue)
             (stage-in "s-text" (stage-text "42" 5.6 -1.7 0.27)))
    (stage-beat 0.5 (stage-in "kind" (stage-text "PRIM" 5.6 0.5 0.24)) (stage-in "hex" (stage-text "0x10" 5.6 1.15 0.18)))
    (stage-beat 0.8)
    (stage-beat 0.4 (fl-low 1) (stage-swap "kind" (stage-text "FN" 5.6 0.5 0.24)) (stage-swap "hex" (stage-text "0x11" 5.6 1.15 0.18)))
    (stage-beat 0.8)
    (stage-beat 0.4 (fl-low 2) (stage-swap "kind" (stage-text "INT" 5.6 0.5 0.24)) (stage-swap "hex" (stage-text "0x12" 5.6 1.15 0.18)))
    (stage-beat 0.8 (stage-say "INT: read the datum as an integer")
             (stage-draw "kind-to" (stage-arrow 5.6 0.2 5.6 -1.15 stage-pink)))
    (stage-beat 1.4)
    (stage-beat 0.4 (stage-out "kind-to") (fl-low 3) (stage-swap "kind" (stage-text "CHAR" 5.6 0.5 0.24))
             (stage-swap "hex" (stage-text "0x13" 5.6 1.15 0.18)))
    (stage-beat 0.6)
    (stage-beat 0.4 (fl-low 4) (stage-swap "kind" (stage-text "STR" 5.6 0.5 0.24)) (stage-swap "hex" (stage-text "0x14" 5.6 1.15 0.18)))
    (stage-beat 0.6)
    (stage-beat 0.4 (fl-low 5) (stage-swap "kind" (stage-text "PTR" 5.6 0.5 0.24)) (stage-swap "hex" (stage-text "0x15" 5.6 1.15 0.18)))
    (stage-beat 0.6 (stage-say "x-expr itself never reads it"))
    (stage-beat 1.2)
    (stage-beat 0.5 (fl-low 0) (fl-off 4) (stage-out "kind") (stage-out "hex")
             (stage-out "ss0") (stage-out "ss1") (stage-out "ss2") (stage-out "sd") (stage-out "s-text"))))
(Heap collect)

(def fl-part5
  (list
    ; 5: OWN, the object owns what its datum points at.
    (stage-beat 0.6 (stage-say "OWN: it owns what its datum points at") (fl-label 5 "OWN") (fl-on 5)
             (stage-atom stage-in "o" -3.0 -1.8 stage-gold stage-blue)
             (stage-in "o-dot" (stage-dot -3.0 -1.8 stage-pink))
             (stage-draw "o-to" (stage-arrow -3.0 -1.8 -1.6 -1.8 stage-pink))
             (stage-in "o-text" (stage-text "\"hello\"" -0.7 -1.8 0.22)))
    (stage-beat 1.2)
    (stage-beat 0.8 (stage-say "freed, it takes the text with it")
             (stage-out "os0") (stage-out "os1") (stage-out "os2") (stage-out "od") (stage-out "o-dot") (stage-out "o-to")
             (stage-out "o-text"))
    (stage-beat 1.0)
    (stage-beat 0.6 (stage-say "without OWN") (fl-off 5)
             (stage-atom stage-in "o" -3.0 -1.8 stage-gold stage-blue)
             (stage-in "o-dot" (stage-dot -3.0 -1.8 stage-pink))
             (stage-in "o-to" (stage-arrow -3.0 -1.8 -1.6 -1.8 stage-pink))
             (stage-in "o-text" (stage-text "\"hello\"" -0.7 -1.8 0.22)))
    (stage-beat 0.6)
    (stage-beat 0.8 (stage-say "the text stays")
             (stage-out "os0") (stage-out "os1") (stage-out "os2") (stage-out "od") (stage-out "o-dot") (stage-out "o-to"))
    (stage-beat 1.2)
    (stage-beat 0.5 (stage-out "o-text"))))
(Heap collect)

(def fl-part6
  (list
    ; 6: RO is advice.
    (stage-beat 0.6 (stage-say "RO: read-only, as advice only") (fl-label 6 "RO") (fl-on 6))
    (stage-beat 1.4)
    (stage-beat 0.4 (fl-off 6))))
(Heap collect)

(def fl-part7
  (list
    ; 7: META, extra header units before the header; the pointer stays.
    (stage-beat 0.6 (stage-say "an atom, and its pointer")
             (stage-in "m0" (stage-cell -1.8 -1.7 0.9 stage-gold)) (stage-in "m1" (stage-cell -0.9 -1.7 0.9 stage-gold))
             (stage-in "m2" (stage-cell 0 -1.7 0.9 stage-gold)) (stage-in "m3" (stage-cell 0.9 -1.7 0.9 stage-blue))
             (stage-in "at0" (stage-text "0" -1.8 -1.0 0.16)) (stage-in "at3" (stage-text "3" 0.9 -1.0 0.16))
             (stage-draw "m-ptr" (stage-arrow -1.8 -3.0 -1.8 -2.2 stage-pink)))
    (stage-beat 1.0)
    (stage-beat 0.8 (stage-say "META: extra units before the header") (fl-label 7 "META") (fl-on 7)
             (stage-from "mx" (stage-cell -2.7 -1.7 0.9 stage-gold) -2)
             (stage-in "at-1" (stage-text "-1" -2.7 -1.0 0.16)))
    (stage-beat 0.8)
    (stage-beat 0.5 (stage-say "the pointer does not move")
             (stage-to "m-ptr" (stage-arrow -1.8 -3.0 -1.8 -2.2 stage-gold)))
    (stage-beat 0.5 (stage-to "m-ptr" (stage-arrow -1.8 -3.0 -1.8 -2.2 stage-pink)))
    (stage-beat 1.2)
    (stage-beat 0.6 (fl-off 7)
             (stage-out "m0") (stage-out "m1") (stage-out "m2") (stage-out "m3") (stage-out "mx") (stage-out "m-ptr")
             (stage-out "at0") (stage-out "at3") (stage-out "at-1"))))
(Heap collect)

(def fl-part8
  (list
    ; 8: SHARED and MARK, the collector's.
    (stage-beat 0.6 (stage-say "with the heap on, two more") (fl-label 8 "SHARED") (fl-label 9 "MARK")
             (fl-on 8) (fl-on 9) (fl-group "g-gc" 9 8 "the collector's"))
    (stage-beat 1.0)
    (stage-beat 0.5 (stage-say "SHARED: always kept"))
    (stage-beat 1.2)
    (stage-beat 0.5 (stage-say "MARK: found by the collector"))
    (stage-beat 1.2)
    (stage-beat 0.4 (fl-off 8) (fl-off 9))))
(Heap collect)

(def fl-part9
  (list
    ; 9: the four general bits are the thread to the engine.
    (stage-beat 0.6 (stage-say "one integer, every bit spoken for") (fl-group "g-store" 7 5 "storage")
             (fl-group "g-type" 4 4 "type"))
    (stage-beat 1.2)
    (stage-beat 0.6 (stage-say "the engine names these four its own way")
             (stage-to "b0" (fl-cell 0 stage-pink)) (stage-to "b1" (fl-cell 1 stage-pink))
             (stage-to "b2" (fl-cell 2 stage-pink)) (stage-to "b3" (fl-cell 3 stage-pink)))
    (stage-beat 0.6 (stage-in "next" (stage-text "next" 5.6 0.5 0.24)))
    (stage-beat 3)))
(Heap collect)

; A part is made, then the heap collected, so that making the figures of the
; whole script never holds more than one part of garbage.
(def fl-steps
  (List append fl-part1 fl-part2 fl-part3 fl-part4 fl-part5 fl-part6 fl-part7 fl-part8 fl-part9))

; With no window, the last frame drawn 160 by 90: how many figures it holds,
; and a pixel inside bit 9's cell.
(stage-main "the flags" fl-steps
  (fn (_ figures)
    (do (display "figures ")
        (write (List length figures))
        (newline)
        (display "bit 9 ")
        (write (Canvas pixel (Scene frame figures () 1 160 90) 37 36))
        (newline))))
