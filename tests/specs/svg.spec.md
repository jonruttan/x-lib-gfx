# Svg: the paths of an SVG drawing, as outlines to fill

A point is (X . Y) in hundredths of the drawing's units.

## numbers and commands

### absolute lines, the numbers after a command's first pair repeating it

```x
(do (import gfx/svg) (Svg paths "<path fill=\"#000\" d=\"M0 0L1 0 1 1z\"/>"))
```
---
    (("#000" ((0 . 0) (100 . 0) (100 . 100))))

### a third decimal rounds the second, and a sign starts a new number

```x
(do (import gfx/svg) (first (rest (first (Svg paths "<path d=\"M0 0L1.005-2.5 3 3z\"/>")))))
```
---
    ((0 . 0) (101 . -250) (300 . 300))

### a cubic is cut into twelve pieces after its start

```x
(do (import gfx/svg) (List length (first (rest (first (Svg paths "<path d=\"M0 0C0 0 12 0 12 0L12 12z\"/>"))))))
```
---
    14

### a half circle's arc is halved till its pieces are short

From 0 0 to 2 0 the way the clock turns, a radius of 1: the top of the
circle, and each quarter's chord is under 1.5 units.

```x
(do (import gfx/svg) (first (rest (first (Svg paths "<path d=\"M0 0A1 1 0 0 1 2 0\"/>")))))
```
---
    ((0 . 0) (100 . -100) (200 . 0))

### an arc of a great radius stays by its chord

Its two arcs the second written without its letter, as the Merida bishop
has them: radii of 26.796 and 56.74 over chords of about 4 units.  No
point strays a unit from the box of the two chords.

```x
(do (import gfx/svg)
  (def c (first (rest (first (Svg paths "<path d=\"M26.53 12.26a26.796 26.796 0 0 0 2.914 2.955 56.74 56.74 0 0 0 3.09 2.455\"/>")))))
  (List fold (fn (_ ok p) (if ok (if (< 2553 (first p)) (if (< (first p) 3353) (if (< 1126 (rest p)) (< (rest p) 1868) #f) #f) #f) #f)) #t c))
```
---
    #t

## even-odd

### a square inside a square, both drawn one way, comes out a hole

```x
(do (import gfx/svg) (List map (fn (_ c) (first c)) (rest (first (Svg paths "<path d=\"M0 0H10V10H0Z M2 2H8V8H2Z\"/>")))))
```
---
    ((0 . 0) (200 . 800))

### filled by the non-zero rule it leaves the middle bare; solid fills it

```x
(do (import gfx/svg) (import gfx/shape) (import gfx/canvas) (import x/core/doors int/)
  (def cs (rest (first (Svg paths "<path d=\"M0 0H10V10H0Z M2 2H8V8H2Z\"/>"))))
  (def at (fn (_ cs) (List map (fn (_ c) (List map (fn (_ p) (pair (int/ (* (first p) 256) 100) (int/ (* (rest p) 256) 100))) c)) cs)))
  (list (Canvas pixel (Shape fill! (Canvas make 10 10) (at cs) (list 9 9 9)) 5 5)
        (Canvas pixel (Shape fill! (Canvas make 10 10) (at cs) (list 9 9 9)) 1 5)
        (Canvas pixel (Shape fill! (Canvas make 10 10) (at (Svg solid cs)) (list 9 9 9)) 5 5)))
```
---
    ((0 0 0 0) (9 9 9 255) (9 9 9 255))

## the drawing

### viewBox

```x
(do (import gfx/svg) (Svg view "<svg viewBox=\"0 0 50 50\"><path d=\"M0 0\"/></svg>"))
```
---
    (0 0 5000 5000)

### a command it does not read is an error

```x
(eq? (lit value) (guard (e (Err label e)) (do (import gfx/svg) (Svg paths "<path d=\"M0 0 B1 1\"/>"))))
```
---
    #t
