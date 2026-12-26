; euler.x -- The dynamics of e^(pi i): a point whose velocity is always i
; times where it is goes round the unit circle, and after time pi it is at
; -1 (gfx/figure, gfx/scene)
;
; Usage:
;   x -f examples/euler.x
;       draws the last frame and prints how many figures it holds and one
;       pixel of it
;
;   SCENES=web x -f examples/euler.x
;       plays it in a browser; the page's address is printed on stderr
;
;   SCENES=sdl x -f examples/euler.x
;       plays it in a window, on a host with SDL3
;
; e^(it) is the motion that starts at 1 with velocity i times its position.
; Times i is a quarter turn, so the velocity is always at right angles to
; the radius and as long as it: the point goes round the circle at unit
; speed, and in time pi it goes half way round.

(include-once "./stage.x")

(import x/num/float Float float-of fsin fcos f-mul f-div)
(import x/core/doors int* int- str-byte-len)

(def eu-pi (Float pi))
(def eu-white (list 255 255 255))

; --- The plane -------------------------------------------------------------

; The unit circle is drawn about EU-CX EU-CY, EU-R across a unit.
(def eu-cx -2.0)
(def eu-cy 0.2)
(def eu-r 2.2)

; The point at ANGLE on the circle K times the unit circle's: (X Y).
(def eu-at
  (fn (_ angle k)
    (list (f-add eu-cx (f-mul (f-mul k eu-r) (fcos angle))) (f-add eu-cy (f-mul (f-mul k eu-r) (fsin angle))))))

(def eu-x (fn (_ p) (first p)))
(def eu-y (fn (_ p) (first (rest p))))

(def eu-line
  (fn (_ x0 y0 x1 y1 colour width) (Figure stroke (Figure line x0 y0 x1 y1) colour width)))

; The axes, the faint circle and the four ticks' names.
(def eu-plane
  (fn (_ verb)
    (stage-all
      (list (verb "re" (eu-line (f-sub eu-cx 3.0) eu-cy (f-add eu-cx 3.0) eu-cy stage-grey 0.03))
            (verb "im" (eu-line eu-cx (f-sub eu-cy 2.9) eu-cx (f-add eu-cy 2.9) stage-grey 0.03))
            (verb "circle" (Figure shift (Figure stroke (Figure circle eu-r) stage-dark 0.04) eu-cx eu-cy))
            (verb "1" (stage-text "1" (f-add eu-cx (f-add eu-r 0.25)) (f-sub eu-cy 0.3) 0.2))
            (verb "-1" (stage-text "-1" (f-sub eu-cx (f-add eu-r 0.35)) (f-sub eu-cy 0.3) 0.2))
            (verb "i" (stage-text "i" (f-add eu-cx 0.25) (f-add eu-cy (f-add eu-r 0.3)) 0.2))
            (verb "-i" (stage-text "-i" (f-add eu-cx 0.3) (f-sub eu-cy (f-add eu-r 0.3)) 0.2))))))

(def eu-plane-names (list "re" "im" "circle" "1" "-1" "i" "-i"))

; --- Lettering -------------------------------------------------------------
;
; A label is a capital HEIGHT high, its box about X Y, a character 6 grid
; units across of which its glyph is 4 (gfx/font).  The font is printable
; ASCII, so pi is drawn here in the same strokes.

; How far across TEXT's box is, a capital H high.
(def eu-width
  (fn (_ text h) (f-mul h (f-div (float-of (int- (int* 6 (str-byte-len text)) 2)) 6.0))))

; pi as N-0 N-1 N-2, a capital H high, its box about X Y: a bar at a small
; letter's height and two legs.
(def eu-pi-glyph
  (fn (_ verb n x y h colour)
    (def g (f-div h 6.0))
    (def base (f-sub y (f-mul 0.5 h)))
    (def top (f-add base (f-mul 4.0 g)))
    (def l (f-sub x (f-mul 2.0 g)))
    (stage-all
      (list (verb (Str8 append n "-0") (eu-line l top (f-add l (f-mul 4.0 g)) top colour 0.04))
            (verb (Str8 append n "-1") (eu-line (f-add l g) top (f-add l (f-mul 0.8 g)) base colour 0.04))
            (verb (Str8 append n "-2") (eu-line (f-add l (f-mul 3.0 g)) top (f-add l (f-mul 3.3 g)) base colour 0.04))))))

(def eu-pi-names (fn (_ n) (list (Str8 append n "-0") (Str8 append n "-1") (Str8 append n "-2"))))

; pi and then TAIL as N-pi and N-tail, the pair's left edge at X.
(def eu-pi-and
  (fn (_ verb n tail x y h)
    (def g (f-div h 6.0))
    (stage-all
      (list (eu-pi-glyph verb (Str8 append n "-pi") (f-add x (f-mul 2.0 g)) y h eu-white)
            (verb (Str8 append n "-tail")
                  (stage-text tail (f-add (f-add x (f-mul 6.0 g)) (f-mul 0.5 (eu-width tail h))) y h))))))

(def eu-pi-and-names (fn (_ n) (pair (Str8 append n "-tail") (eu-pi-names (Str8 append n "-pi")))))

; e^(pi i) with its left edge at X, letters a capital H high: e, then pi
; and i raised and smaller, as t-e t-pi t-i.
(def eu-raised 0.55)

(def eu-power
  (fn (_ verb x y h)
    (def s (f-mul eu-raised h))
    (def g (f-div s 6.0))
    (def ew (eu-width "e" h))
    (def sy (f-add y (f-mul 0.45 h)))
    (def pl (f-add (f-add x ew) (f-mul 0.15 h)))
    (stage-all
      (list (verb "t-e" (stage-text "e" (f-add x (f-mul 0.5 ew)) y h))
            (eu-pi-glyph verb "t-pi" (f-add pl (f-mul 2.0 g)) sy s eu-white)
            (verb "t-i" (stage-text "i" (f-add pl (f-mul 8.0 g)) sy s))))))

; Where the power's tail starts, for a power at X a capital H high: after
; e, the gap, the raised pi and i (10 of their grid units) and a space as
; wide as the one in the tail.
(def eu-after-power
  (fn (_ x h)
    (f-add (f-add (f-add x (eu-width "e" h)) (f-mul 0.15 h))
           (f-add (f-mul 10.0 (f-div (f-mul eu-raised h) 6.0)) h))))

; The title's tail, TEXT in COLOUR, after a power at X: t-eq.
(def eu-tail
  (fn (_ verb text x y h colour)
    (verb "t-eq"
          (Figure stroke (stage-text text (f-add (eu-after-power x h) (f-mul 0.5 (eu-width text h))) y h) colour 0.04))))

(def eu-title-names (List append (list "t-e" "t-i" "t-eq") (eu-pi-names "t-pi")))

; --- Motion ----------------------------------------------------------------

; NAME is drawn last from now on, over the rest; nothing moves.
(def eu-on-top
  (fn (_ name)
    (fn (_ state) (list () () (stage-set (stage-del state name) name (stage-get state name))))))

; NAME's figure is (AT V) as V goes evenly from V0 to V1 with the progress.
(def eu-move
  (fn (_ name at v0 v1)
    (fn (_ state)
      (list (list name)
            (list (fn (_ p) (at (f-add v0 (f-mul (f-sub v1 v0) (float-of p))))))
            (stage-set state name (at v1))))))

; The moving point at ANGLE: a gold dot.
(def eu-point
  (fn (_ angle)
    ((fn (_ p) (Figure shift (Figure fill (Figure stroke (Figure circle 0.12) stage-gold 0.02) stage-gold) (eu-x p) (eu-y p)))
     (eu-at angle 1.0))))

; Its velocity at ANGLE: i times the position, a quarter turn on, length 1.
(def eu-velocity
  (fn (_ angle)
    ((fn (_ p) (stage-arrow (eu-x p) (eu-y p)
                            (f-sub (eu-x p) (f-mul eu-r (fsin angle))) (f-add (eu-y p) (f-mul eu-r (fcos angle)))
                            stage-pink))
     (eu-at angle 1.0))))

; The radius to the point at ANGLE, grey.
(def eu-radius
  (fn (_ angle) ((fn (_ p) (eu-line eu-cx eu-cy (eu-x p) (eu-y p) stage-grey 0.04)) (eu-at angle 1.0))))

; The arc the point has traced from 1 to ANGLE: the circle drawn that share
; of the way round, from its rightmost point anticlockwise.
(def eu-arc
  (fn (_ angle)
    ((Figure create (Figure shift (Figure stroke (Figure circle eu-r) stage-gold 0.06) eu-cx eu-cy))
     (f-div angle (f-mul 2.0 eu-pi)))))

; The point, its velocity, its radius and its arc, from ANGLE A0 to A1.
(def eu-sweep
  (fn (_ a0 a1)
    (stage-all
      (list (eu-move "arc" eu-arc a0 a1)
            (eu-move "radius" eu-radius a0 a1)
            (eu-move "velocity" eu-velocity a0 a1)
            (eu-move "point" eu-point a0 a1)))))

; --- The real line ---------------------------------------------------------
;
; 0 at EU-ZERO on the line EU-ROW, one unit a unit across.

(def eu-zero -5.5)
(def eu-row -0.5)

; At time T: the point at e^t, and its velocity, as long as e^t, above it.
(def eu-real-point
  (fn (_ t)
    (Figure shift (Figure fill (Figure stroke (Figure circle 0.12) stage-gold 0.02) stage-gold)
                  (f-add eu-zero (Float exp t)) eu-row)))

(def eu-real-velocity
  (fn (_ t)
    ((fn (_ x) (stage-arrow x (f-add eu-row 0.4) (f-add x (Float exp t)) (f-add eu-row 0.4) stage-pink))
     (f-add eu-zero (Float exp t)))))

; --- The steps -------------------------------------------------------------

(def eu-title-x -2.24)
(def eu-title-y 0.4)
(def eu-title-h 0.7)

(def eu-end-x 1.9)
(def eu-end-y 0.6)
(def eu-end-h 0.6)

(def eu-part1
  (list
    ; 1: the claim, and the question.
    (stage-beat 1.2 (eu-power stage-in eu-title-x eu-title-y eu-title-h)
             (eu-tail stage-in "= -1" eu-title-x eu-title-y eu-title-h eu-white))
    (stage-beat 1.5)
    (stage-beat 0.8 (stage-say "why is it -1?")
             (eu-tail stage-swap "= ?" eu-title-x eu-title-y eu-title-h stage-grey))
    (stage-beat 1.5)
    (stage-beat 0.6 (stage-all (List map stage-out eu-title-names)))))
(Heap collect)

(def eu-part2
  (list
    ; 2: the real case: velocity equal to position runs away.
    (stage-beat 1.0 (stage-say "e^t: velocity = position")
             (stage-in "line" (eu-line -6.3 eu-row 6.3 eu-row stage-grey 0.03))
             (stage-in "zero" (stage-text "0" eu-zero (f-sub eu-row 0.4) 0.2))
             (stage-in "one" (stage-text "1" (f-add eu-zero 1.0) (f-sub eu-row 0.4) 0.2)))
    (stage-beat 0.8 (stage-in "rpoint" (eu-real-point 0.0)) (stage-draw "rvel" (eu-real-velocity 0.0)))
    (stage-beat 1.0)
    (stage-beat 3.5 (stage-say "it runs away, faster and faster")
             (eu-move "rpoint" eu-real-point 0.0 1.5) (eu-move "rvel" eu-real-velocity 0.0 1.5))
    (stage-beat 1.2)
    (stage-beat 0.6 (stage-all (List map stage-out (list "line" "zero" "one" "rpoint" "rvel"))))))
(Heap collect)

(def eu-z 0.5)

; The vector at ANGLE, 0.8 of a unit long, in COLOUR.
(def eu-vector
  (fn (_ colour)
    (fn (_ angle) ((fn (_ p) (stage-arrow eu-cx eu-cy (eu-x p) (eu-y p) colour)) (eu-at angle 0.8)))))

(def eu-part3
  (list
    ; 3: times i is a quarter turn.
    (stage-beat 1.0 (stage-say "times i: a quarter turn") (eu-plane stage-in))
    (stage-beat 0.8 (stage-draw "z" ((eu-vector stage-gold) eu-z))
             (stage-in "z-name" (stage-text "z" (eu-x (eu-at eu-z 0.95)) (eu-y (eu-at eu-z 0.95)) 0.22)))
    (stage-beat 0.5 (stage-in "iz" ((eu-vector stage-pink) eu-z)))
    (stage-beat 1.6 (eu-move "iz" (eu-vector stage-pink) eu-z (f-add eu-z (f-mul 0.5 eu-pi))))
    (stage-beat 0.5 (stage-in "iz-name"
                              ((fn (_ p) (stage-text "iz" (eu-x p) (eu-y p) 0.22)) (eu-at (f-add eu-z (f-mul 0.5 eu-pi)) 0.97))))
    (stage-beat 1.2 (stage-say "the same length, at right angles"))
    (stage-beat 0.6 (stage-all (List map stage-out (list "z" "z-name" "iz" "iz-name"))))))
(Heap collect)

(def eu-part4
  (list
    ; 4: the rule for e^(it), at the start.
    (stage-beat 0.8 (stage-say "e^(it): velocity = i times position")
             (stage-in "arc" (eu-arc 0.0)) (stage-in "radius" (eu-radius 0.0)) (stage-in "point" (eu-point 0.0)))
    (stage-beat 1.0)
    (stage-beat 0.8 (stage-say "at 1, the velocity is i: straight up")
             (stage-draw "velocity" (eu-velocity 0.0)) (eu-on-top "point"))
    (stage-beat 1.5)))
(Heap collect)

(def eu-half-pi (f-mul 0.5 eu-pi))
(def eu-quarter-at (eu-at (f-mul 0.25 eu-pi) 1.25))

(def eu-part5
  (list
    ; 5 and 6: always at right angles and length 1, it turns: at i after pi/2.
    (stage-beat 0.6 (stage-say "always at right angles, always length 1"))
    (stage-beat 3.5 (eu-sweep 0.0 eu-half-pi))
    (stage-beat 0.8 (stage-say "time pi/2: a quarter of the way round")
             (eu-pi-and stage-in "q" "/2" (eu-x eu-quarter-at) (eu-y eu-quarter-at) 0.26))
    (stage-beat 1.8)))
(Heap collect)

(def eu-part7
  (list
    ; 7: on to -1 after pi.
    (stage-beat 3.5 (stage-say "on round, still at right angles")
             (eu-sweep eu-half-pi eu-pi) (stage-all (List map stage-out (eu-pi-and-names "q"))))
    (stage-beat 0.8 (stage-say "time pi: half way round, at -1")
             (eu-pi-glyph stage-in "h" (f-sub eu-cx 0.6) (f-add eu-cy (f-add eu-r 0.35)) 0.3 eu-white))
    (stage-beat 2.0)))
(Heap collect)

(def eu-part8
  (list
    ; 8: the claim again, answered.
    (stage-beat 1.0 (eu-power stage-in eu-end-x eu-end-y eu-end-h)
             (eu-tail stage-in "= ?" eu-end-x eu-end-y eu-end-h stage-grey))
    (stage-beat 0.9 (stage-say "so e^(pi i) = -1")
             (eu-tail stage-swap "= -1" eu-end-x eu-end-y eu-end-h stage-gold))
    (stage-beat 3.0)))
(Heap collect)

(def eu-steps (List append eu-part1 eu-part2 eu-part3 eu-part4 eu-part5 eu-part7 eu-part8))

; With no window, the last frame drawn 160 by 90: how many figures it holds,
; and a pixel inside the point, at -1.
(stage-main "the dynamics of e^(pi i)" eu-steps
  (fn (_ figures)
    (do (display "figures ")
        (write (List length figures))
        (newline)
        (display "point ")
        (write (Canvas pixel (Scene frame figures () 1 160 90) 32 42))
        (newline))))
