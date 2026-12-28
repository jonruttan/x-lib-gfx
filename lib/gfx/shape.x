; shape.x -- Shape: outlines filled and stroked on a canvas, their edges
; anti-aliased.
;
; A point is (X . Y), each an integer in 1/256 of a pixel: (256 . 512) is
; one pixel right and two down from the canvas's top left corner.  A
; contour is a list of points, closed from its last to its first; contours
; is a list of them, filled by the non-zero rule, so a contour wound the
; other way inside another is a hole.
;
; An outline is drawn in two steps.  Its coverage is gathered into a mask,
; a canvas whose alpha is the share of each pixel the outline covers, and
; the mask is drawn in a colour by (Canvas stamp!).  A stroke is the union
; of a quadrilateral a segment and a disc a point, gathered into one mask,
; so a translucent stroke is no darker where its pieces overlap.
;
; Coverage is exact area.  Each edge adds, a row at a time, the signed area
; to its right to one word a pixel; a running sum along the row is then the
; pixel's coverage, 131072 a whole pixel.
;
; The outline is packed into words first, each contour its count and then
; its points, a count of 0 after the last.  Five kernels work on words:
; one cuts curves flat, one finds the points' bounds, one makes a stroke's
; quadrilaterals and discs, one walks the packed edges and one sums the rows
; into the mask, so no point passes through a list on its way to a mask
; drawn from curves (paths!).  Each is written once as an integer function
; over addresses (x/tool/word-form) and compiled the way Canvas's are:
; adopted only after the compiled ones write what the pure ones write, once
; the kernels have done %jit-threshold steps or on (Shape jit!).
;
; A quotient of a negative number rounds toward zero, as int/ does in both
; the pure and the compiled kernels.  On a 4-byte word
; every product fits while an edge runs under 16384 pixels across.
(module gfx/shape)

(import gfx/canvas)
(import x/tool/compiled)
(import x/tool/word-form word-form-pure)
(import x/codec/bytes)

(import x/core/doors int& int* int+ int- int->ptr int/ int< int= ptr->int ptr-ref ptr-ref-word ptr-set-word! str->ptr)

(def %fail (fn (_ what) (Err raise (lit value) (Str8 append "Shape: " what) ())))

; --- The row sum, as a form ------------------------------------------------
;
; A is the row's words and D its pixels.  The word at I becomes the running
; sum, ACC plus what the edges left there, and the pixel's alpha its
; magnitude: 255 from a whole pixel up, else rounded.  A row has N pixels
; and one word more, where an edge in the last column leaves its remainder.

(def %alpha!
  (fn (_ v)
    (list (lit if) (list (lit <) 131071 v)
      (lit (%mem-byte-set-at! d (+ (<< i 2) 3) 255))
      (list (lit %mem-byte-set-at!) (lit d) (lit (+ (<< i 2) 3))
        (list (lit >>) (list (lit +) (list (lit *) v 255) 65536) 17)))))

(def %cover-form
  (list (lit fn) (lit (self a d i n h acc))
    (list (lit if) (lit (< i n))
      (list (lit do)
        (lit (%mem-set-at! a i (+ acc (%mem-ref-at a i))))
        (list (lit if) (lit (< (%mem-ref-at a i) 0))
          (%alpha! (lit (- 0 (%mem-ref-at a i))))
          (%alpha! (lit (%mem-ref-at a i))))
        (lit (self a d (+ i 1) n h (%mem-ref-at a i))))
      (list (lit if) (lit (< 1 h))
        (list (lit self) (list (lit +) (lit a) (list (lit *) (lit (+ n 1)) %word-size))
          (lit (+ d (<< n 2))) 0 (lit n) (lit (- h 1)) 0)
        0))))

; --- The edge walk, as a form ----------------------------------------------
;
; The walk keeps what it knows in words at S, named here in order.  The
; first six are the caller's: the mask's words, a row's count of them, the
; mask's width and height in 1/256, and where its corner is on the canvas,
; taken from every point as it is read.  POS is the word of the contour's
; count among the packed words at P.
;
; The source below names them: (get NAME) reads one, (put! NAME V) stores
; one, (add! I V) adds V to the mask's word I, and (least A B) and
; (most A B) are the lesser and the greater.

(def %fields
  (lit (acc w1 xmax ymax ox oy pos n i x0 y0 x1 y1 dir dy adx sx xrel rem ya xa yb xb d rb lo hi span end xl done t u v)))

(def %field-in
  (fn (_ fields name)
    ((fn (self k names)
       (match ((null? names) (%fail "no such field"))
              ((eq? (first names) name) k)
              (#t (self (int+ k 1) (rest names)))))
     0 fields)))

(def %field (fn (_ name) (%field-in %fields name)))

; FORM with its words at S named by FIELDS, and (abs A) its magnitude.
; HEADS is (fn (_ f) -> a form, or nil): a kernel's own shorthands, each
; expanded in turn.
(def %expand-in
  (fn (_ fields heads form)
    ((fn (self f)
       (match
         ((pair? f)
           (match
             ((eq? (first f) (lit get))
               (list (lit %mem-ref-at) (lit s) (%field-in fields (first (rest f)))))
             ((eq? (first f) (lit put!))
               (list (lit %mem-set-at!) (lit s) (%field-in fields (first (rest f))) (self (first (rest (rest f))))))
             ((eq? (first f) (lit add!))
               ((fn (_ at i v)
                  (list (lit %mem-set-at!) at i (list (lit +) (list (lit %mem-ref-at) at i) v)))
                (list (lit %mem-ref-at) (lit s) (%field-in fields (lit acc)))
                (self (first (rest f)))
                (self (first (rest (rest f))))))
             ((eq? (first f) (lit least))
               ((fn (_ a b) (list (lit if) (list (lit <) a b) a b))
                (self (first (rest f))) (self (first (rest (rest f))))))
             ((eq? (first f) (lit most))
               ((fn (_ a b) (list (lit if) (list (lit <) a b) b a))
                (self (first (rest f))) (self (first (rest (rest f))))))
             ((eq? (first f) (lit abs))
               ((fn (_ a) (list (lit if) (list (lit <) a 0) (list (lit -) 0 a) a))
                (self (first (rest f)))))
             (#t ((fn (_ e) (if (null? e) (List map self f) (self e))) (heads f)))))
         (#t f)))
     form)))

(def %no-heads (fn (_ f) ()))

; MODE is where the walk is: 0 at a contour, 1 at its next edge, 2 at an
; edge's constants, 3 at the edge's next row, 4 at the row's next column.
;
; An edge runs down from X0 Y0 to X1 Y1, DIR 1 when its contour runs down
; it and -1 when up.  At YA it is XREL across from X0 with REM over DY left
; of the division, so the next row's is one division more and exact.  A
; row's piece from LO to HI covers D of the row's height; within a column
; it leaves D times the room right of its middle to that column and the
; rest to the next, 512 a column's width.  What lies left of the mask is
; left of all of it; what lies right of it is right of none.
(def %walk-form
  (%expand-in %fields %no-heads
    (lit
      (fn (self s p mode)
        (match
          ((= mode 0)
            (if (< (%mem-ref-at p (get pos)) 1)
              0
              (do (put! n (%mem-ref-at p (get pos)))
                  (put! i 0)
                  (self s p 1))))
          ((= mode 1)
            (if (< (get i) (get n))
              (do (put! t (+ (get pos) (+ 1 (<< (get i) 1))))
                  (put! u (+ (get pos) (+ 1 (<< (if (= (+ (get i) 1) (get n)) 0 (+ (get i) 1)) 1))))
                  (put! i (+ (get i) 1))
                  (if (< (%mem-ref-at p (+ (get t) 1)) (%mem-ref-at p (+ (get u) 1)))
                    (do (put! x0 (- (%mem-ref-at p (get t)) (get ox)))
                        (put! y0 (- (%mem-ref-at p (+ (get t) 1)) (get oy)))
                        (put! x1 (- (%mem-ref-at p (get u)) (get ox)))
                        (put! y1 (- (%mem-ref-at p (+ (get u) 1)) (get oy)))
                        (put! dir 1))
                    (do (put! x0 (- (%mem-ref-at p (get u)) (get ox)))
                        (put! y0 (- (%mem-ref-at p (+ (get u) 1)) (get oy)))
                        (put! x1 (- (%mem-ref-at p (get t)) (get ox)))
                        (put! y1 (- (%mem-ref-at p (+ (get t) 1)) (get oy)))
                        (put! dir -1)))
                  (self s p 2))
              (do (put! pos (+ (get pos) (+ 1 (<< (get n) 1))))
                  (self s p 0))))
          ((= mode 2)
            (match
              ((= (get y0) (get y1)) (self s p 1))
              ((< (get y1) 1) (self s p 1))
              ((< (get y0) (get ymax))
                (do (put! dy (- (get y1) (get y0)))
                    (if (< (get x1) (get x0))
                      (do (put! adx (- (get x0) (get x1))) (put! sx -1))
                      (do (put! adx (- (get x1) (get x0))) (put! sx 1)))
                    (put! xrel 0)
                    (put! rem 0)
                    (put! ya (get y0))
                    (put! xa (get x0))
                    (self s p 3)))
              (#t (self s p 1))))
          ((= mode 3)
            (match
              ((< (get ya) (get y1))
                (match
                  ((< (get ya) (get ymax))
                    (do (put! t (<< (+ (>> (get ya) 8) 1) 8))
                        (if (< (get t) (get y1))
                          (do (put! yb (get t))
                              (put! u (+ (get rem) (* (get adx) (- (get yb) (get ya)))))
                              (put! v (/ (get u) (get dy)))
                              (put! xrel (+ (get xrel) (get v)))
                              (put! rem (- (get u) (* (get v) (get dy))))
                              (put! xb (+ (get x0) (* (get sx) (get xrel)))))
                          (do (put! yb (get y1))
                              (put! xb (get x1))))
                        (put! d (- (get yb) (get ya)))
                        (put! lo (least (get xa) (get xb)))
                        (put! hi (most (get xa) (get xb)))
                        (put! rb (* (>> (get ya) 8) (get w1)))
                        (put! t (get ya))
                        (put! ya (get yb))
                        (put! xa (get xb))
                        (match
                          ((< (get t) 0) (self s p 3))
                          ((< (get hi) 1)
                            (do (add! (get rb) (* (get dir) (* (get d) 512)))
                                (self s p 3)))
                          ((< (get lo) (get xmax))
                            (if (= (get lo) (get hi))
                              (do (put! u (>> (get lo) 8))
                                  (put! v (<< (- (get lo) (<< (get u) 8)) 1))
                                  (add! (+ (get rb) (get u)) (* (get dir) (* (get d) (- 512 (get v)))))
                                  (add! (+ (get rb) (+ (get u) 1)) (* (get dir) (* (get d) (get v))))
                                  (self s p 3))
                              (do (put! span (- (get hi) (get lo)))
                                  (put! end (least (get hi) (get xmax)))
                                  (if (< (get lo) 0)
                                    (do (put! done (/ (* (get d) (- 0 (get lo))) (get span)))
                                        (add! (get rb) (* (get dir) (* (get done) 512)))
                                        (put! xl 0))
                                    (do (put! done 0)
                                        (put! xl (get lo))))
                                  (self s p 4))))
                          (#t (self s p 3)))))
                  (#t (self s p 1))))
              (#t (self s p 1))))
          (#t
            (if (< (get xl) (get end))
              (do (put! u (>> (get xl) 8))
                  (put! t (least (<< (+ (get u) 1) 8) (get hi)))
                  (put! v (/ (* (get d) (- (get t) (get lo))) (get span)))
                  (add! (+ (get rb) (get u))
                    (* (get dir) (* (- (get v) (get done)) (- 512 (- (+ (get xl) (get t)) (<< (get u) 9))))))
                  (add! (+ (get rb) (+ (get u) 1))
                    (* (get dir) (* (- (get v) (get done)) (- (+ (get xl) (get t)) (<< (get u) 9)))))
                  (put! xl (get t))
                  (put! done (get v))
                  (self s p 4))
              (self s p 3))))))))

; --- Curves cut flat, as a form --------------------------------------------
;
; A chain of K cubics is its points, two words each from word C of B: P0,
; then C1 C2 P3 a curve.  Each curve is halved until both control points
; are within 181/3 of its chord's thirds each way, which keeps it within a
; quarter pixel of the chord, or 16 times; the end of each flat piece is
; written at word OUT of O, two words a point.  While WRITE is 0 nothing
; is written and OUT only counts.  MOVED becomes 1 once a point is not FX
; FY, the chain's first.  The halves are made in a frame of 16 words a
; depth at the start of B, the left half and then the right, so the right
; is still there once the left is done.  Halving rounds toward zero.  A
; compiled call that is not a tail call takes at most four arguments, so B
; is a word of the state and D is -1 while the chain's curves are taken in
; turn, then each curve's depth.

(def %flat-fields (lit (b o out fx fy moved write t)))

(def %flat-heads
  (fn (_ f)
    ((fn (_ h k)
       (match
         ((eq? h (lit X)) (list (lit %mem-ref-at) (lit (get b)) (list (lit +) (lit c) (int* 2 k))))
         ((eq? h (lit Y)) (list (lit %mem-ref-at) (lit (get b)) (list (lit +) (lit c) (int+ 1 (int* 2 k)))))
         ((eq? h (lit R)) (list (lit %mem-ref-at) (lit (get b)) (list (lit +) (lit (* d 16)) k)))
         ((eq? h (lit F!)) (list (lit %mem-set-at!) (lit (get b)) (list (lit +) (lit (* d 16)) k) (first (rest (rest f)))))
         (#t ())))
     (first f) (if (pair? (rest f)) (first (rest f)) 0))))

(def %flat-form
  (%expand-in %flat-fields %flat-heads
    (lit
      (fn (self s c k d)
        (if (< d 0)
          (if (< 0 k)
            (do (self s c 0 0)
                (self s (+ c 6) (- k 1) -1))
            0)
          (do (put! t 0)
              (if (< d 16)
                (if (< (abs (- (* 3 (X 1)) (+ (* 2 (X 0)) (X 3)))) 182)
                  (if (< (abs (- (* 3 (X 2)) (+ (X 0) (* 2 (X 3))))) 182)
                    (if (< (abs (- (* 3 (Y 1)) (+ (* 2 (Y 0)) (Y 3)))) 182)
                      (if (< (abs (- (* 3 (Y 2)) (+ (Y 0) (* 2 (Y 3))))) 182) (put! t 1) 0)
                      0)
                    0)
                  0)
                (put! t 1))
              (if (< 0 (get t))
                (do (if (< 0 (get write))
                      (do (%mem-set-at! (get o) (get out) (X 3))
                          (%mem-set-at! (get o) (+ (get out) 1) (Y 3)))
                      0)
                    (if (= (X 3) (get fx))
                      (if (= (Y 3) (get fy)) 0 (put! moved 1))
                      (put! moved 1))
                    (put! out (+ (get out) 2)))
                (do (F! 0 (X 0)) (F! 1 (Y 0))
                    (F! 2 (/ (+ (X 0) (X 1)) 2)) (F! 3 (/ (+ (Y 0) (Y 1)) 2))
                    (F! 8 (/ (+ (X 1) (X 2)) 2)) (F! 9 (/ (+ (Y 1) (Y 2)) 2))
                    (F! 12 (/ (+ (X 2) (X 3)) 2)) (F! 13 (/ (+ (Y 2) (Y 3)) 2))
                    (F! 14 (X 3)) (F! 15 (Y 3))
                    (F! 4 (/ (+ (R 2) (R 8)) 2)) (F! 5 (/ (+ (R 3) (R 9)) 2))
                    (F! 10 (/ (+ (R 8) (R 12)) 2)) (F! 11 (/ (+ (R 9) (R 13)) 2))
                    (F! 6 (/ (+ (R 4) (R 10)) 2)) (F! 7 (/ (+ (R 5) (R 11)) 2))
                    (F! 8 (R 6)) (F! 9 (R 7))
                    (self s (* d 16) 0 (+ d 1))
                    (self s (+ (* d 16) 8) 0 (+ d 1))))))))))

; --- Bounds, as a form -----------------------------------------------------
;
; The least and greatest X and Y of the points packed at P from word POS,
; K left of the contour there, into X0 Y0 X1 Y1, which start as a point.

(def %bounds-fields (lit (x0 y0 x1 y1)))

(def %bounds-form
  (%expand-in %bounds-fields %no-heads
    (lit
      (fn (self s p pos k)
        (if (< 0 k)
          (do (put! x0 (least (get x0) (%mem-ref-at p pos)))
              (put! y0 (least (get y0) (%mem-ref-at p (+ pos 1))))
              (put! x1 (most (get x1) (%mem-ref-at p pos)))
              (put! y1 (most (get y1) (%mem-ref-at p (+ pos 1))))
              (self s p (+ pos 2) (- k 1)))
          (if (< (%mem-ref-at p pos) 1)
            0
            (self s p (+ pos 1) (%mem-ref-at p pos))))))))

; --- A stroke's outline, as a form -----------------------------------------
;
; The lines packed at LW, each its count and points, and at CW a word a
; line, 1 to join its last point to its first.  Each line's segments become
; quadrilaterals HALF wide each side, then each point a disc, the DN points
; at TW moved onto it; all are packed from word OUT of O as contours.  A
; segment's direction is doubled or halved until its longer side is 2048 to
; 4095, so that its length, the integer square root, is known to one part
; in 2048.  MODE is where it is: 0 at a line, 1 at its next segment, 2 at
; its next disc, 3 to 6 a segment's quadrilateral, 7 a disc's points.

(def %outline-fields
  (lit (o lw cw tw dn half out pos li n i closed px py qx qy ex ey m nn x y j)))

(def %outline-heads
  (fn (_ f)
    (match
      ((eq? (first f) (lit LX))
        (list (lit %mem-ref-at) (lit (get lw)) (list (lit +) (lit (get pos)) (list (lit +) 1 (list (lit <<) (first (rest f)) 1)))))
      ((eq? (first f) (lit LY))
        (list (lit %mem-ref-at) (lit (get lw)) (list (lit +) (lit (get pos)) (list (lit +) 2 (list (lit <<) (first (rest f)) 1)))))
      ((eq? (first f) (lit O!))
        (list (lit %mem-set-at!) (lit (get o)) (list (lit +) (lit (get out)) (first (rest f))) (first (rest (rest f)))))
      (#t ()))))

(def %outline-form
  (%expand-in %outline-fields %outline-heads
    (lit
      (fn (self s mode)
        (match
          ((= mode 0)
            (if (< (%mem-ref-at (get lw) (get pos)) 1)
              0
              (do (put! n (%mem-ref-at (get lw) (get pos)))
                  (put! closed (%mem-ref-at (get cw) (get li)))
                  (put! i 0)
                  (self s 1))))
          ((= mode 1)
            (match
              ((< (+ (get i) 1) (get n))
                (do (put! px (LX (get i))) (put! py (LY (get i)))
                    (put! qx (LX (+ (get i) 1))) (put! qy (LY (+ (get i) 1)))
                    (put! i (+ (get i) 1))
                    (self s 3)))
              ((< 0 (get closed))
                (do (put! closed 0)
                    (put! px (LX (- (get n) 1))) (put! py (LY (- (get n) 1)))
                    (put! qx (LX 0)) (put! qy (LY 0))
                    (self s 3)))
              (#t (do (put! i 0) (self s 2)))))
          ((= mode 2)
            (if (< (get i) (get n))
              (do (O! 0 (get dn))
                  (put! px (LX (get i))) (put! py (LY (get i)))
                  (put! j 0)
                  (self s 7))
              (do (put! pos (+ (get pos) (+ 1 (<< (get n) 1))))
                  (put! li (+ (get li) 1))
                  (self s 0))))
          ((= mode 3)
            (do (put! ex (- (get qx) (get px)))
                (put! ey (- (get qy) (get py)))
                (if (= (get ex) 0)
                  (if (= (get ey) 0) (self s 1) (self s 4))
                  (self s 4))))
          ((= mode 4)
            (do (put! m (most (abs (get ex)) (abs (get ey))))
                (match
                  ((< 4095 (get m)) (do (put! ex (/ (get ex) 2)) (put! ey (/ (get ey) 2)) (self s 4)))
                  ((< (get m) 2048) (do (put! ex (* (get ex) 2)) (put! ey (* (get ey) 2)) (self s 4)))
                  (#t (do (put! nn (+ (* (get ex) (get ex)) (* (get ey) (get ey))))
                          (put! x 32768)
                          (self s 5))))))
          ((= mode 5)
            (do (put! y (/ (+ (get x) (/ (get nn) (get x))) 2))
                (if (< (get y) (get x))
                  (do (put! x (get y)) (self s 5))
                  (self s 6))))
          ((= mode 6)
            (do (put! m (/ (* (- 0 (get ey)) (get half)) (get x)))
                (put! nn (/ (* (get ex) (get half)) (get x)))
                (O! 0 4)
                (O! 1 (+ (get px) (get m))) (O! 2 (+ (get py) (get nn)))
                (O! 3 (+ (get qx) (get m))) (O! 4 (+ (get qy) (get nn)))
                (O! 5 (- (get qx) (get m))) (O! 6 (- (get qy) (get nn)))
                (O! 7 (- (get px) (get m))) (O! 8 (- (get py) (get nn)))
                (put! out (+ (get out) 9))
                (self s 1)))
          (#t
            (if (< (get j) (get dn))
              (do (O! (+ 1 (<< (get j) 1)) (+ (%mem-ref-at (get tw) (<< (get j) 1)) (get px)))
                  (O! (+ 2 (<< (get j) 1)) (+ (%mem-ref-at (get tw) (+ 1 (<< (get j) 1))) (get py)))
                  (put! j (+ (get j) 1))
                  (self s 7))
              (do (put! out (+ (get out) (+ 1 (<< (get dn) 1))))
                  (put! i (+ (get i) 1))
                  (self s 2)))))))))

(def %forms (list %cover-form %walk-form %flat-form %bounds-form %outline-form))

(def %pure (List map word-form-pure %forms))

; The kernels in use: the pure ones until the compiled ones are installed,
; and the pure ones again whenever Compiled installs them (before a state
; image is written).
(def %k-cover ())
(def %k-walk ())
(def %k-flat ())
(def %k-bounds ())
(def %k-outline ())

(def %install!
  (fn (_ ks)
    (set! %k-cover (List ref 0 ks))
    (set! %k-walk (List ref 1 ks))
    (set! %k-flat (List ref 2 ks))
    (set! %k-bounds (List ref 3 ks))
    (set! %k-outline (List ref 4 ks))))

(%install! %pure)

; --- Words -----------------------------------------------------------------

(def %words (fn (_ n) (first (Bytes zeros (int* n %word-size)))))
(def %at (fn (_ buf) (ptr->int (str->ptr buf))))
(def %put! (fn (_ a i v) (ptr-set-word! (int->ptr a) (int* i %word-size) v)))
(def %get (fn (_ a i) (ptr-ref-word (int->ptr a) (int* i %word-size))))

; Each field's word, by name.
(def %w-acc (%field (lit acc)))
(def %w-w1 (%field (lit w1)))
(def %w-xmax (%field (lit xmax)))
(def %w-ymax (%field (lit ymax)))
(def %w-ox (%field (lit ox)))
(def %w-oy (%field (lit oy)))
(def %f-b (%field-in %flat-fields (lit b)))
(def %f-o (%field-in %flat-fields (lit o)))
(def %f-out (%field-in %flat-fields (lit out)))
(def %f-fx (%field-in %flat-fields (lit fx)))
(def %f-fy (%field-in %flat-fields (lit fy)))
(def %f-moved (%field-in %flat-fields (lit moved)))
(def %f-write (%field-in %flat-fields (lit write)))
(def %o-field (fn (_ name) (%field-in %outline-fields name)))
(def %o-o (%o-field (lit o)))
(def %o-lw (%o-field (lit lw)))
(def %o-cw (%o-field (lit cw)))
(def %o-tw (%o-field (lit tw)))
(def %o-dn (%o-field (lit dn)))
(def %o-half (%o-field (lit half)))

; A kernel's words are counted once: a list's length is walked.
(def %n-fields (List length %fields))
(def %n-flat-fields (List length %flat-fields))
(def %n-outline-fields (List length %outline-fields))

; A drawing walks its lists by these and not by List's methods: a send to
; List makes some 200 objects before it meets an item, and a figure drawn
; made a dozen of them.

; How many items L holds, and N more.
(def %count (fn (self l n) (match ((null? l) n) (#t (self (rest l) (int+ n 1))))))

; The first of each of ITEMS.
(def %firsts
  (fn (self items) (match ((null? items) ()) (#t (pair (first (first items)) (self (rest items)))))))

; POINTS, each (X . Y), two words each from word AT of A: the word after.
(def %pack-points!
  (fn (self a at points)
    (if (null? points)
      at
      (do (%put! a at (first (first points)))
          (%put! a (int+ at 1) (rest (first points)))
          (self a (int+ at 2) (rest points))))))

; The points of the line whose count is at word POS of A.
(def %points-at
  (fn (_ a pos)
    ((fn (self k acc)
       (if (int< k 0)
         acc
         (self (int- k 1) (pair (pair (%get a (int+ pos (int+ 1 (int* 2 k)))) (%get a (int+ pos (int+ 2 (int* 2 k))))) acc))))
     (int- (%get a pos) 1) ())))

; --- The compiled kernels, adopted only when they agree --------------------

(def %check-n 16)
(def %check-h 12)

; Rows of words no kernel could sum right by accident: both signs, and
; running sums past a whole pixel either way.
(def %check-words
  (fn (_)
    (def n (int* (int+ %check-n 1) %check-h))
    (def b (%words n))
    ((fn (self i)
       (when (int< i n)
         (do (%put! (%at b) i
               (int* (int- (int& (int+ (int* i 37) (int+ (int/ (int* i i) 8) 11)) 255) 128) 700))
             (self (int+ i 1)))))
     0)
    b))

; An outline for the walk: a triangle off three sides of the mask, one
; inside it wound the other way, a rectangle of upright and level edges, and
; a triangle left of the mask.  Each is X Y X Y ...
(def %check-outline
  (lit ((-300 -200 5000 900 2100 4100)
        (1500 1200 1800 2400 2600 1300)
        (64 64 64 700 1000 700 1000 64)
        (-900 300 -500 2000 -100 600))))

(def %check-packed
  (fn (_)
    (def b (%words 64))
    (List fold
      (fn (_ pos flat)
        (do (%put! (%at b) pos (int/ (List length flat) 2))
            (List fold (fn (_ k v) (do (%put! (%at b) k v) (int+ k 1))) (int+ pos 1) flat)))
      0 %check-outline)
    b))

; A chain of two curves for the flattening: points of both signs, one curve
; long enough to be halved deep and one that bends back on itself.
(def %check-chain
  (list (pair -3000 500) (pair 9000 -7000) (pair 20000 30000) (pair 100 40)
        (pair -500 6000) (pair 7000 7000) (pair -20 -9000)))

(def %same?
  (fn (self a b i n)
    (match ((int< i n) (match ((int= (ptr-ref a i 1) (ptr-ref b i 1)) (self a b (int+ i 1) n)) (#t #f)))
           (#t #t))))

(def %same-words? (fn (_ a b n) (%same? (str->ptr a) (str->ptr b) 0 (int* n %word-size))))

; Each kernel run pure and by the candidate on copies of one buffer, what
; the two wrote then compared byte for byte.
(def %agrees?
  (fn (_ engine)
    (def cover
      (fn (_ k)
        (def a (%check-words))
        (def d (first (Bytes zeros (int* 4 (int* %check-n %check-h)))))
        (k (%at a) (%at d) 0 %check-n %check-h 0)
        (pair a d)))
    (def walk
      (fn (_ k)
        (def a (%words (int* (int+ %check-n 1) %check-h)))
        (def s (%words (List length %fields)))
        (def p (%check-packed))
        (%put! (%at s) (%field (lit acc)) (%at a))
        (%put! (%at s) (%field (lit w1)) (int+ %check-n 1))
        (%put! (%at s) (%field (lit xmax)) (int* %check-n 256))
        (%put! (%at s) (%field (lit ymax)) (int* %check-h 256))
        (%put! (%at s) %w-ox 64)
        (%put! (%at s) %w-oy -128)
        (k (%at s) (%at p) 0)
        a))
    ; Counted, then written: (COUNT POINTS STATE).
    (def flat
      (fn (_ k)
        (def b (%words (int+ 256 (int* 2 (List length %check-chain)))))
        (def s (%words (List length %flat-fields)))
        (%pack-points! (%at b) 256 %check-chain)
        (def go!
          (fn (_ o write)
            (%put! (%at s) %f-b (%at b))
            (%put! (%at s) %f-o o)
            (%put! (%at s) %f-out 0)
            (%put! (%at s) %f-fx (first (first %check-chain)))
            (%put! (%at s) %f-fy (rest (first %check-chain)))
            (%put! (%at s) %f-moved 0)
            (%put! (%at s) %f-write write)
            (k (%at s) 256 2 -1)
            (%get (%at s) %f-out)))
        (def n (go! 0 0))
        (def o (%words (int+ n 2)))
        (go! (%at o) 1)
        (list n o (%get (%at s) %f-moved))))
    (def bounds
      (fn (_ k)
        (def p (%check-packed))
        (def s (%words 4))
        (List for-each (fn (_ i) (%put! (%at s) i (%get (%at p) (int+ 1 (int& i 1))))) (list 0 1 2 3))
        (k (%at s) (%at p) 0 0)
        s))
    (def outline
      (fn (_ k)
        (def lw (%check-packed))
        (def cw (%words 4))
        (def tw (%check-words))
        (def o (%words 261))
        (def s (%words (List length %outline-fields)))
        (%put! (%at cw) 0 1)
        (%put! (%at cw) 2 1)
        (List for-each (fn (_ f) (%put! (%at s) (%o-field (first f)) (rest f)))
          (list (pair (lit o) (%at o)) (pair (lit lw) (%at lw)) (pair (lit cw) (%at cw)) (pair (lit tw) (%at tw))
                (pair (lit dn) 5) (pair (lit half) 300)))
        (k (%at s) 0)
        o))
    (def pc (cover (List ref 0 %pure)))
    (def ec (cover (List ref 0 engine)))
    (def pf (flat (List ref 2 %pure)))
    (def ef (flat (List ref 2 engine)))
    (match
      ((if (%same-words? (first pc) (first ec) (int* (int+ %check-n 1) %check-h)) #f #t) #f)
      ((if (%same? (str->ptr (rest pc)) (str->ptr (rest ec)) 0 (int* 4 (int* %check-n %check-h))) #f #t) #f)
      ((if (%same-words? (walk (List ref 1 %pure)) (walk (List ref 1 engine)) (int* (int+ %check-n 1) %check-h)) #f #t) #f)
      ((if (int= (first pf) (first ef)) #f #t) #f)
      ((if (%same-words? (first (rest pf)) (first (rest ef)) (int+ (first pf) 2)) #f #t) #f)
      ((if (int= (first (rest (rest pf))) (first (rest (rest ef)))) #f #t) #f)
      ((if (%same-words? (bounds (List ref 3 %pure)) (bounds (List ref 3 engine)) 4) #f #t) #f)
      (#t (%same-words? (outline (List ref 4 %pure)) (outline (List ref 4 engine)) 261)))))

; Canvas's bar: a build is tried once the kernels have done this many
; steps.  A step is a mask's pixel, or a word a curve's flat points or a
; stroke's outline is written in: a picture of many small lines, such as
; a label, works mostly on points.
(def %jit-threshold 65536)
(def %drawn 0)
(def %entry ())

(def %jit-try!
  (fn (_)
    (when (null? %entry)
      (set! %entry
        (Compiled make-on-demand (lit shape) %pure
          (fn (_)
            (import x/tool/word-form-jit)
            ((prim-ref (lit word-form) (lit jit-make)) %forms %agrees?))
          %install!)))
    ((fn (_ entry)
       (when (eq? (entry state) (lit interpreted)) (entry compile!))
       (eq? (entry state) (lit compiled)))
     %entry)))

(def %drawing
  (fn (_ n)
    (when (null? %entry)
      (do (set! %drawn (int+ %drawn n))
          (unless (int< %drawn %jit-threshold) (%jit-try!))))))

; --- Masks -----------------------------------------------------------------

(def %min (fn (_ a b) (if (int< b a) b a)))
(def %max (fn (_ a b) (if (int< a b) b a)))

; V / 256 rounded down, and rounded up, for either sign.
(def %floor8 (fn (_ v) (if (int< v 0) (int- 0 (int/ (int- 255 v) 256)) (int/ v 256))))
(def %ceil8 (fn (_ v) (int- 0 (%floor8 (int- 0 v)))))

; (MINX MINY MAXX MAXY) over every point of the lines packed at A, of
; which there is at least one.
(def %bounds
  (fn (_ a)
    ((fn (_ s)
       (do (%put! (%at s) 0 (%get a 1))
           (%put! (%at s) 1 (%get a 2))
           (%put! (%at s) 2 (%get a 1))
           (%put! (%at s) 3 (%get a 2))
           (%k-bounds (%at s) a 0 0)
           (list (%get (%at s) 0) (%get (%at s) 1) (%get (%at s) 2) (%get (%at s) 3))))
     (%words 4))))

; The pixels the bounds B hold, within LEFT TOP to RIGHT BOTTOM when CLIP:
; (X Y WIDTH HEIGHT), or () when there is none.
(def %frame
  (fn (_ b clip left top right bottom)
    ((fn (_ x0 y0 x1 y1)
       (if (if (int< x0 x1) (int< y0 y1) #f)
         (list x0 y0 (int- x1 x0) (int- y1 y0))
         ()))
     (if clip (%max left (%floor8 (first b))) (%floor8 (first b)))
     (if clip (%max top (%floor8 (first (rest b)))) (%floor8 (first (rest b))))
     (if clip (%min right (%ceil8 (first (rest (rest b))))) (%ceil8 (first (rest (rest b)))))
     (if clip (%min bottom (%ceil8 (first (rest (rest (rest b)))))) (%ceil8 (first (rest (rest (rest b)))))))))

; The mask of the outline packed at P over FRAME: (X Y CANVAS).
(def %render
  (fn (_ p frame)
    (def w (first (rest (rest frame))))
    (def h (first (rest (rest (rest frame)))))
    (def acc (%words (int* (int+ w 1) h)))
    (def s (%words %n-fields))
    (def m (Canvas make w h))
    (%put! (%at s) %w-acc (%at acc))
    (%put! (%at s) %w-w1 (int+ w 1))
    (%put! (%at s) %w-xmax (int* w 256))
    (%put! (%at s) %w-ymax (int* h 256))
    (%put! (%at s) %w-ox (int* 256 (first frame)))
    (%put! (%at s) %w-oy (int* 256 (first (rest frame))))
    (%drawing (int* w h))
    (%k-walk (%at s) p 0)
    (%k-cover (%at acc) (%at (first (rest (rest m)))) 0 w h 0)
    (list (first frame) (first (rest frame)) m)))

; LISTS of points packed as lines, each its count and its points, a count
; of 0 after the last; a list of no points is left out.  Answers
; (BUFFER . KEPT), KEPT #t or #f a list, BUFFER () when none is kept.
(def %pack-lists
  (fn (_ lists)
    (def kept (List map (fn (_ l) (if (null? l) #f #t)) lists))
    (def n (List fold (fn (_ n l) (if (null? l) n (int+ n (int+ 1 (int* 2 (List length l)))))) 1 lists))
    (if (int< n 2)
      (pair () kept)
      ((fn (_ b)
         (do (List fold
               (fn (_ pos l)
                 (if (null? l)
                   pos
                   (do (%put! (%at b) pos (List length l))
                       (%pack-points! (%at b) (int+ pos 1) l))))
               0 lists)
             (pair b kept)))
       (%words n)))))

; The mask of the lines packed in B, clipped as %frame clips, or () when no
; pixel is held.
(def %mask
  (fn (_ b clip left top right bottom)
    ((fn (_ frame) (if (null? frame) () (%render (%at b) frame)))
     (if (null? b) () (%frame (%bounds (%at b)) clip left top right bottom)))))

; The mask M, from %mask, drawn on C in COLOUR.
(def %stamp!
  (fn (_ c m colour)
    (unless (null? m)
      ((fn (_ pic)
         (Canvas stamp! c (first m) (first (rest m)) pic 0 0 (first pic) (first (rest pic)) colour))
       (first (rest (rest m)))))
    c))

(def %fill!
  (fn (_ c b colour)
    (%stamp! c (%mask b #t 0 0 (first c) (first (rest c))) colour)))

; --- Curves ----------------------------------------------------------------

; The chain SPAN of the points at B cut by the kernel whose words are at S,
; its points from word OUT of O when WRITE is 1: (OUT . MOVED).
(def %flat-run!
  (fn (_ s b span o out write)
    (%put! s %f-b b)
    (%put! s %f-o o)
    (%put! s %f-out out)
    (%put! s %f-fx (%get b (first span)))
    (%put! s %f-fy (%get b (int+ (first span) 1)))
    (%put! s %f-moved 0)
    (%put! s %f-write write)
    (%k-flat s (first span) (rest span) -1)
    (pair (%get s %f-out) (int< 0 (%get s %f-moved)))))

; A chain counted, R its run: (KEPT SPAN . WORDS), WORDS its points'.
(def %flat-entry (fn (_ span all r) (pair (match (all #t) (#t (rest r))) (pair span (first r)))))

(def %flat-entries
  (fn (self s b spans all)
    (match
      ((null? spans) ())
      ((null? (first spans)) (pair (pair #f ()) (self s b (rest spans) all)))
      (#t (pair (%flat-entry (first spans) all (%flat-run! s b (first spans) 0 0 0))
                (self s b (rest spans) all))))))

; The words the kept ENTRIES' lines take, and N more.
(def %flat-words
  (fn (self entries n)
    (match
      ((null? entries) n)
      ((first (first entries)) (self (rest entries) (int+ n (int+ 3 (rest (rest (first entries)))))))
      (#t (self (rest entries) n)))))

; The chain SPAN written as a line at word HDR of LB, WORDS its points':
; the word after it.
(def %flat-line!
  (fn (_ s b lb span words hdr)
    (%put! lb hdr (int+ 1 (int/ words 2)))
    (%put! lb (int+ hdr 1) (%get b (first span)))
    (%put! lb (int+ hdr 2) (%get b (int+ (first span) 1)))
    (%flat-run! s b span lb (int+ hdr 3) 1)
    (int+ hdr (int+ 3 words))))

(def %flat-lines!
  (fn (self s b lb entries hdr)
    (match
      ((null? entries) ())
      ((first (first entries))
        (self s b lb (rest entries)
          (%flat-line! s b lb (first (rest (first entries))) (rest (rest (first entries))) hdr)))
      (#t (self s b lb (rest entries) hdr)))))

; Chains of curves, P0 then C1 C2 P3 a curve, cut flat and packed as
; lines: each line its count, P0 and the end of each flat piece.  BB holds
; the chains' points, two words each, the words before the first the
; kernel's own (%room), and SPANS is each chain's first word and count of
; curves, (WORD . CURVES), or () for no points.  Unless ALL, a chain whose
; points are all its first is left out.  Answers (BUFFER . KEPT), as
; %pack-lists does.
(def %flatten-spans
  (fn (_ bb spans all)
    (def b (%at bb))
    (def ss (%words %n-flat-fields))
    ; Each chain counted first, then written.
    (def entries (%flat-entries (%at ss) b spans all))
    (def n (%flat-words entries 1))
    (%drawing n)
    (def lb (match ((int< n 2) ()) (#t (%words n))))
    (unless (null? lb) (%flat-lines! (%at ss) b (%at lb) entries 0))
    (pair lb (%firsts entries))))

; The word a chain's first point is packed at: the words before it are the
; cutting kernel's own.
(def %lead 256)

; A zeroed buffer with room for ROWS points after the kernel's words.
(def %room (fn (_ rows) (%words (int+ %lead (int* 2 rows)))))

; CHAINS, each a list of points, packed for %flatten-spans: (BUFFER .
; SPANS).
(def %pack-chains
  (fn (_ chains)
    ((fn (_ bb)
       (pair bb
         ((fn (self chs at)
            (match
              ((null? chs) ())
              ((null? (first chs)) (pair () (self (rest chs) at)))
              (#t (pair (pair at (int/ (int- (List length (first chs)) 1) 3))
                        (self (rest chs) (%pack-points! (%at bb) at (first chs)))))))
          chains %lead)))
     (%room (List fold (fn (_ n ch) (int+ n (List length ch))) 0 chains)))))

; As %flatten-spans, of CHAINS, each a list of points.
(def %flatten
  (fn (_ chains all)
    ((fn (_ packed) (%flatten-spans (first packed) (rest packed) all))
     (%pack-chains chains))))

; --- Strokes ---------------------------------------------------------------

; A disc of radius R about 0 0 as four cubics, wound as a segment's
; quadrilateral is: a line of its points.
(def %disc
  (fn (_ r)
    (def k (int/ (int* r 2262) 4096))
    (def n (int- 0 r))
    (def j (int- 0 k))
    (first
      (%flatten
        (list (list (pair r 0) (pair r j) (pair k n) (pair 0 n) (pair j n) (pair n j) (pair n 0)
                    (pair n k) (pair j r) (pair 0 r) (pair k r) (pair r k) (pair r 0)))
        #t))))

; The last disc cut, (RADIUS DISC): the strokes of a play are of few
; widths, and a disc is the same for all of one.
(def %disc-kept (list -1 ()))

(def %disc-keep!
  (fn (_ r disc) (%set-first! %disc-kept r) (%set-first! (rest %disc-kept) disc) disc))

(def %disc-of
  (fn (_ r) (match ((int= r (first %disc-kept)) (first (rest %disc-kept))) (#t (%disc-keep! r (%disc r))))))

; Word I of JOINS made 1: the word after.
(def %join! (fn (_ joins i) (%put! joins i 1) (int+ i 1)))

; A word of JOINS is 1 for each of CLOSED that is #t, from word I.
(def %joins!
  (fn (self joins i closed)
    (match
      ((null? closed) ())
      ((first closed) (self joins (%join! joins i) (rest closed)))
      (#t (self joins (int+ i 1) (rest closed))))))

; How many points the lines packed at A hold.
(def %points-in
  (fn (_ a)
    ((fn (self pos n)
       ((fn (_ k) (if (int< k 1) n (self (int+ pos (int+ 1 (int* 2 k))) (int+ n k))))
        (%get a pos)))
     0 0)))

; The mask of strokes WIDTH wide along the lines packed in B on a canvas CW
; x CH, CLOSED #t or #f a line: a quadrilateral a segment and a disc a
; point, all packed as one outline, so lines that cross are drawn once.  The
; frame is the points' bounds and half the width more, and a pixel past
; that for the disc's rounding.
(def %stroke-mask
  (fn (_ b closed width cw ch)
    (def half (int/ width 2))
    (def pad (int+ half 256))
    (def bd (if (null? b) () (%bounds (%at b))))
    (def frame
      (if (null? bd)
        ()
        (%frame (list (int- (first bd) pad) (int- (first (rest bd)) pad)
                      (int+ (first (rest (rest bd))) pad) (int+ (first (rest (rest (rest bd)))) pad))
                #t 0 0 cw ch)))
    (if (null? frame)
      ()
      (do
        (def disc (%disc-of half))
        (def dn (%get (%at disc) 0))
        (def joins (%words (%count closed 0)))
        (%joins! (%at joins) 0 closed)
        (def words (int+ 1 (int* (%points-in (%at b)) (int+ 10 (int* 2 dn)))))
        (def out (%words words))
        (%drawing words)
        (def ss (%words %n-outline-fields))
        (%put! (%at ss) %o-o (%at out))
        (%put! (%at ss) %o-lw (%at b))
        (%put! (%at ss) %o-cw (%at joins))
        (%put! (%at ss) %o-tw (int+ (%at disc) %word-size))
        (%put! (%at ss) %o-dn dn)
        (%put! (%at ss) %o-half half)
        (%k-outline (%at ss) 0)
        (%render (%at out) frame)))))

; Each of ITEMS whose KEPT is #t.
(def %kept
  (fn (self items kept)
    (match ((null? items) ())
           ((first kept) (pair (first items) (self (rest items) (rest kept))))
           (#t (self (rest items) (rest kept))))))

(def %strokes!
  (fn (_ c lines width colour)
    ((fn (_ packed)
       (%stamp! c (%stroke-mask (first packed) (%kept (List map first lines) (rest packed)) width (first c) (first (rest c)))
                colour))
     (%pack-lists (List map rest lines)))))

; Each of PATHS' span, and whether each is joined end to start when
; stroked: a closed one all of which is drawn.
(def %path-spans
  (fn (self paths) (match ((null? paths) ()) (#t (pair (rest (rest (first paths))) (self (rest paths)))))))

(def %path-joins
  (fn (self paths)
    (match
      ((null? paths) ())
      ((first (first paths)) (pair (first (rest (first paths))) (self (rest paths))))
      (#t (pair #f (self (rest paths)))))))

; PATHS, each (CLOSED WHOLE . SPAN), SPAN a chain of curves packed in BB as
; %flatten-spans takes one: the closed ones filled in FILL, then every one
; stroked WIDTH wide in STROKE.
(def %packed!
  (fn (_ c bb paths fill stroke width)
    ((fn (_ masks)
       (do (%stamp! c (first masks) fill)
           (%stamp! c (rest masks) stroke)
           c))
     (%masks c bb paths (if (null? fill) #f #t) (if (null? stroke) #f #t) width))))

; The masks PATHS are drawn with on a canvas the size of C, (FILL .
; STROKE): the closed paths' insides when FILL?, every path's line WIDTH
; wide when STROKE?, and () for one not asked for or that holds no pixel.
; A mask does not hold a colour, so paths drawn again in another colour
; are stamped again from it.
(def %masks
  (fn (_ c bb paths fill? stroke? width)
    (def closed? (fn (self ps) (match ((null? ps) #t) ((first (first ps)) (self (rest ps))) (#t #f))))
    (def spans (%path-spans paths))
    (def lines (if (if stroke? #t (closed? paths)) (%flatten-spans bb spans #f) ()))
    (def filled
      (if fill?
        (%mask (first (if (closed? paths) lines (%flatten-spans bb (%kept spans (%firsts paths)) #f)))
               #t 0 0 (first c) (first (rest c)))
        ()))
    (pair filled
      (if stroke?
        (%stroke-mask (first lines) (%kept (%path-joins paths) (rest lines)) width (first c) (first (rest c)))
        ()))))

; As %packed!, PATHS each (CLOSED WHOLE . POINTS), POINTS a list.
(def %paths!
  (fn (_ c paths fill stroke width)
    ((fn (_ packed)
       (%packed! c (first packed)
         (List map (fn (_ p span) (pair (first p) (pair (first (rest p)) span))) paths (rest packed))
         fill stroke width))
     (%pack-chains (List map (fn (_ p) (rest (rest p))) paths)))))

(def-class Shape ()
  (doc "Outlines filled and stroked on a canvas, their edges anti-aliased. A point is (X . Y), each in 1/256 of a pixel; a contour is a list of points, closed from its last to its first. An outline's coverage is gathered into a mask and the mask drawn by (Canvas stamp!). The loops that cut curves flat, outline strokes, walk the edges and sum their areas into the mask are compiled once a process when they have done 65,536 steps, a step a mask's pixel or a word of points written, and only after they agree with the pure-x loops."
    (example "(do (import gfx/canvas) (Canvas pixel (Shape fill! (Canvas make 4 4) (list (list (pair 256 256) (pair 768 256) (pair 768 768) (pair 256 768))) (list 9 8 7)) 2 2))" "(9 8 7 255)")
    (see fill!) (see stroke!))
  (static
    (method mask (self (param contours LIST "Contours, each a list of (X . Y) points"))
      (doc "The coverage of CONTOURS, filled by the non-zero rule: a canvas over the pixels they touch whose alpha is the share of each pixel inside, 255 a whole pixel, its colours zero. A contour wound the other way inside another is a hole. The canvas is as large as the outline, wherever it lies."
        (returns LIST "(X Y CANVAS), the canvas and the pixel its top left corner is at; () when the contours have no point or their bounds hold no pixel")
        (example "(do (import gfx/canvas) (def m (Shape mask (list (list (pair 128 0) (pair 384 0) (pair 384 256) (pair 128 256))))) (list (first m) (first (rest m)) (Canvas pixel (first (rest (rest m))) 0 0) (Canvas pixel (first (rest (rest m))) 1 0)))" "(0 0 (0 0 0 128) (0 0 0 128))"))
      (%mask (first (%pack-lists contours)) #f 0 0 0 0))

    (method fill! (self (param c LIST "The canvas drawn on")
                        (param contours LIST "Contours, each a list of (X . Y) points")
                        (param colour LIST "(R G B) or (R G B A)"))
      (doc "Draw COLOUR over the canvas inside CONTOURS, by the non-zero rule, at each pixel by the share of it inside. Only the part on the canvas is gathered and drawn."
        (returns LIST "The canvas")
        (example "(do (import gfx/canvas) (Canvas pixel (Shape fill! (Canvas make 2 1) (list (list (pair 0 0) (pair 384 0) (pair 384 256) (pair 0 256))) (list 255 255 255)) 1 0))" "(128 128 128 128)"))
      (%fill! c (first (%pack-lists contours)) colour))

    (method stroke! (self (param c LIST "The canvas drawn on")
                          (param points LIST "The line's (X . Y) points")
                          (param width INTEGER "The line's width in 1/256 of a pixel, 2 or more")
                          (param colour LIST "(R G B) or (R G B A)")
                          (param closed BOOL "#t to join the last point to the first"))
      (doc "Draw a line WIDTH wide through POINTS in COLOUR, round at its ends and its joins. Where its pieces overlap it is drawn once, so a translucent line is even. Raises a label 'value when WIDTH is under 2."
        (returns LIST "The canvas")
        (example "(do (import gfx/canvas) (Canvas pixel (Shape stroke! (Canvas make 4 4) (list (pair 256 512) (pair 768 512)) 512 (list 9 8 7) #f) 1 1))" "(9 8 7 255)"))
      (when (int< width 2) (%fail "stroke!: WIDTH is at least 2"))
      (%strokes! c (list (pair closed points)) width colour))

    (method strokes! (self (param c LIST "The canvas drawn on")
                           (param lines LIST "Lines, each (CLOSED . POINTS): #t to join the last point to the first, then the (X . Y) points")
                           (param width INTEGER "The lines' width in 1/256 of a pixel, 2 or more")
                           (param colour LIST "(R G B) or (R G B A)"))
      (doc "Draw every line WIDTH wide in COLOUR as stroke! draws one, all of them together: where two lines cross or touch they are drawn once, and the cost is one drawing's. Raises a label 'value when WIDTH is under 2."
        (returns LIST "The canvas")
        (example "(do (import gfx/canvas) (def c (Shape strokes! (Canvas make 6 6) (list (pair #f (list (pair 256 768) (pair 1280 768))) (pair #f (list (pair 768 256) (pair 768 1280)))) 512 (list 200 0 0 128))) (list (Canvas pixel c 1 2) (Canvas pixel c 2 2) (Canvas pixel c 2 4)))" "((100 0 0 128) (100 0 0 128) (100 0 0 128))"))
      (when (int< width 2) (%fail "strokes!: WIDTH is at least 2"))
      (%strokes! c lines width colour))

    (method paths! (self (param c LIST "The canvas drawn on")
                         (param paths LIST "Paths, each (CLOSED WHOLE . POINTS): POINTS a chain of cubic curves, P0 then C1 C2 P3 a curve, each point (X . Y)")
                         (param fill LIST "(R G B) or (R G B A), or nil for no fill")
                         (param stroke LIST "(R G B) or (R G B A), or nil for no stroke")
                         (param width INTEGER "The stroke's width in 1/256 of a pixel, 2 or more"))
      (doc "Draw PATHS of curves: each cut flat as cubic cuts one, then the closed ones filled together in FILL as fill! fills, then every one stroked together WIDTH wide in STROKE as strokes! strokes, its last point joined to its first where it is CLOSED and WHOLE. A path whose points all cut to its first draws nothing. Raises a label 'value when there is a stroke and WIDTH is under 2."
        (returns LIST "The canvas")
        (example "(do (import gfx/canvas) (Canvas pixel (Shape paths! (Canvas make 4 4) (list (list #t #t (pair 256 256) (pair 427 256) (pair 597 256) (pair 768 256) (pair 768 427) (pair 768 597) (pair 768 768) (pair 597 768) (pair 427 768) (pair 256 768) (pair 256 597) (pair 256 427) (pair 256 256))) (list 9 8 7) () 2) 2 2))" "(9 8 7 255)"))
      (when (if (null? stroke) #f (int< width 2)) (%fail "paths!: WIDTH is at least 2"))
      (%paths! c paths fill stroke width))

    (method room (self (param rows INTEGER "How many points to make room for"))
      (doc "A zeroed buffer for packed!, and the word its first point goes at: a point is two words, X then Y in 1/256 of a pixel, and a path's points follow one another."
        (returns LIST "(BUFFER . FIRST)")
        (example "(rest (Shape room 4))" "256"))
      (pair (%room rows) %lead))

    (method packed! (self (param c LIST "The canvas drawn on")
                          (param buffer STRING "The paths' points, in a buffer room made")
                          (param paths LIST "Paths, each (CLOSED WHOLE FIRST . CURVES): the word its first point is at and how many cubic curves follow it, three points a curve")
                          (param fill LIST "(R G B) or (R G B A), or nil for no fill")
                          (param stroke LIST "(R G B) or (R G B A), or nil for no stroke")
                          (param width INTEGER "The stroke's width in 1/256 of a pixel, 2 or more"))
      (doc "Draw PATHS as paths! draws them, their points already packed in BUFFER: no list of points is made. Raises when there is a stroke and WIDTH is less than 2."
        (returns LIST "The canvas")
        (sample "(Shape packed! canvas buffer (list (pair #t (pair #t (pair 256 4)))) (list 9 8 7) () 2)" "the canvas, the path filled"))
      (when (if (null? stroke) #f (int< width 2)) (%fail "packed!: WIDTH is at least 2"))
      (%packed! c buffer paths fill stroke width))

    (method masks (self (param c LIST "A canvas of the size drawn on")
                        (param buffer STRING "The paths' points, in a buffer room made")
                        (param paths LIST "Paths, as packed! takes them")
                        (param fill? BOOL "Whether the closed paths' insides are wanted")
                        (param stroke? BOOL "Whether the paths' lines are wanted")
                        (param width INTEGER "The stroke's width in 1/256 of a pixel, 2 or more"))
      (doc "What packed! draws PATHS with, before any colour: a mask of the closed paths' insides and a mask of every path's line. Paths drawn again in another colour are stamped from the same masks by stamp!, with nothing cut again. Raises when STROKE? and WIDTH is less than 2."
        (returns LIST "(FILL . STROKE), each a mask, or nil for one not asked for or holding no pixel")
        (sample "(Shape masks canvas buffer (list (pair #t (pair #t (pair 256 4)))) #t #f 2)" "(MASK), the path's inside"))
      (when (if stroke? (int< width 2) #f) (%fail "masks: WIDTH is at least 2"))
      (%masks c buffer paths fill? stroke? width))

    (method stamp! (self (param c LIST "The canvas drawn on")
                         (param mask LIST "A mask from masks, or nil")
                         (param colour LIST "(R G B) or (R G B A)"))
      (doc "Draw a mask in COLOUR; nil draws nothing."
        (returns LIST "The canvas")
        (sample "(Shape stamp! canvas (first (Shape masks canvas buffer paths #t #f 2)) (list 9 8 7))" "the canvas, the paths filled"))
      (%stamp! c mask colour))

    (method cubic (self (param p0 LIST "The start, (X . Y)")
                        (param p1 LIST "The first control point")
                        (param p2 LIST "The second control point")
                        (param p3 LIST "The end"))
      (doc "The points of a cubic Bezier curve, from P0 to P3 as they are, with as many between as keep the lines through them within a quarter pixel of the curve."
        (returns LIST "Points, P0 first and P3 last")
        (example "(Shape cubic (pair 0 0) (pair 100 0) (pair 200 0) (pair 300 0))" "((0 . 0) (300 . 0))"))
      (%points-at (%at (first (%flatten (list (list p0 p1 p2 p3)) #t))) 0))

    (method jit! (self)
      (doc "Build and adopt the compiled loops (JIT; ARM64 and x86-64 backends) now, if they write the check outline and rows exactly as the pure-x loops do. Idempotent. Answers #t when they are in use, #f when they are not: the pure-x loops carry on, writing the same masks."
        (returns BOOL "#t when the compiled loops are in use")
        (sample "(Shape jit!)" "#t"))
      (%jit-try!))))

(doc (provide gfx/shape Shape)
  "Outlines filled and stroked on a canvas with anti-aliased edges, points in 1/256 of a pixel: (Shape fill! c contours colour), stroke!, mask and cubic."
  (example "(Shape cubic (pair 0 0) (pair 100 0) (pair 200 0) (pair 300 0))" "((0 . 0) (300 . 0))"))
