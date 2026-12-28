; scene.x -- Scene: figures and animations drawn as frames, and played.
;
; A frame is a canvas, black behind, with each figure drawn on it in order
; and then each animation's figure at one progress.  The frame is 8 units
; high whatever the canvas (gfx/figure).
;
; A stage is where frames are shown: (FRONT WINDOW WIDTH HEIGHT RATE
; STOPPED).  FRONT is a class that answers Sdl's messages (window/sdl,
; window/web, window/linux); open, show!, poll and close are the four sent.
; RATE is the most frames shown a second.  STOPPED is a cell, #t once the
; window was closed: playing and waiting on a stopped stage show nothing
; and answer at once, so a script of scenes runs out.
;
; Playing goes by the clock.  Each frame is drawn at the share of the time
; gone, eased, so animations last what they were given however long a frame
; takes, and the last frame is the animations' end.  The figures that do
; not change are drawn once a play, and each frame is a copy of that with
; the animations' figures drawn on.  The heap is collected before a play's
; first frame, and at the start of a wait; not after a play's last, where
; the play or the wait that follows collects, and a second collect would
; hold the picture still.  Between a play's frames it is collected after
; a frame only when a collect fits in what is left of the frame's time, or
; when the objects made since the last collect number what the play began
; with.
(module gfx/scene)

(import gfx/canvas)
(import gfx/shape)
(import gfx/figure)
(import x/sys/posix)
(import x/num/float Float float-of f-div f-mul f-sub)
(import x/num/tensor)
(import x/num/matrix)

(import x/core/doors int* int+ int- int/ int<)

(def %one (float-of 1))
(def %two (float-of 2))
(def %three (float-of 3))
(def %million (float-of 1000000))

(def %smooth (fn (_ p) (f-mul (f-mul p p) (f-sub %three (f-mul %two p)))))

(def %frame
  (fn (_ figures animations progress width height)
    ((fn (_ c)
       (do (List for-each (fn (_ f) (Figure draw! c f)) figures)
           (List for-each (fn (_ a) (Figure draw! c (a progress))) animations)
           c))
     (Canvas fill! (Canvas make width height) 0 0 width height (list 0 0 0)))))

(def %after
  (fn (_ figures animations)
    (List append figures (List map (fn (_ a) (a 1)) animations))))

; --- A stage's parts -------------------------------------------------------

(def %front (fn (_ s) (first s)))
(def %window (fn (_ s) (first (rest s))))
(def %width (fn (_ s) (first (rest (rest s)))))
(def %height (fn (_ s) (first (rest (rest (rest s))))))
(def %rate (fn (_ s) (first (rest (rest (rest (rest s)))))))
(def %stopped (fn (_ s) (first (rest (rest (rest (rest (rest s))))))))

(def %stopped? (fn (_ s) (first (%stopped s))))

; --- Playing ---------------------------------------------------------------

; Microseconds since T0, a (Sys time-of-day).
(def %since
  (fn (_ t0)
    ((fn (_ t1) (int+ (int* (int- (first t1) (first t0)) 1000000) (int- (rest t1) (rest t0))))
     (Sys time-of-day))))

(def %micros (fn (_ seconds) (Float ->int (f-mul (float-of seconds) %million))))

; Every event waiting is read; a quit or a close stops the stage.
(def %events!
  (fn (self s)
    ((fn (_ e)
       (unless (null? e)
         (do (when (if (eq? (first e) (lit quit)) #t (eq? (first e) (lit close)))
               (%set-first! (%stopped s) #t))
             (self s))))
     ((%front s) poll))))

(def %show!
  (fn (_ s figures animations progress)
    ((%front s) show! (%window s)
      (first (rest (rest (%frame figures animations progress (%width s) (%height s))))))))

; Each of ANIMATIONS' figure at PROGRESS drawn on C.  A frame of a play
; walks its lists itself: a send to List makes some 200 objects before it
; meets an item.
(def %draw-each!
  (fn (self c animations progress)
    (unless (null? animations)
      (do (Figure draw! c ((first animations) progress))
          (self c (rest animations) progress)))))

; A frame from BACK, the frame of the figures that do not change: C, a
; canvas the play keeps, made a copy of it with the animations' figures
; drawn on.  The front end has what it shows by the time show! answers.
(def %show-over!
  (fn (_ s c back animations progress)
    (do (Canvas copy! c 0 0 back 0 0 (%width s) (%height s))
        (%draw-each! c animations progress)
        ((%front s) show! (%window s) (first (rest (rest c)))))))

; The microseconds left of a frame's time, STARTED microseconds after T0.
(def %left
  (fn (_ s t0 started) (int- (int/ 1000000 (%rate s)) (int- (%since t0) started))))

; Sleep what is left of a frame's time.
(def %pace!
  (fn (_ s t0 started)
    ((fn (_ left) (when (int< 0 left) (Sys usleep left))) (%left s t0 started))))

; A play's collecting is kept in KEPT, (MICROS LIVE SINCE LEFT), set in
; place: how long the last collect took, the objects the play began with,
; the frames shown since the last collect, and the frames still to show
; before the heap is counted.  Counting the heap walks it, so it is not
; done every frame.

; Collect the heap.  The heap is counted next after as many frames as this
; collect came after.
(def %live (fn (_ kept) (first (rest kept))))
(def %shown (fn (_ kept) (rest (rest kept))))
(def %to-show (fn (_ kept) (rest (rest (rest kept)))))

(def %collect!
  (fn (_ kept)
    ((fn (_ t0 since)
       (do (Heap collect)
           (%set-first! kept (%since t0))
           (%set-first! (%shown kept) 0)
           (%set-first! (%to-show kept) (if (int< 0 since) since 1))))
     (Sys time-of-day) (first (%shown kept)))))

; After a frame: collect when a collect as long as the last fits in what is
; left of the frame's time.  Failing that, once the frames to wait are
; shown, count the heap, and collect when the objects made since the last
; collect have reached the number the play began with; when they have not,
; count again after as many frames more as have been shown.  The heap grows
; to about twice what is live, three times at most.
(def %tidy!
  (fn (_ s t0 started kept)
    (do (%set-first! (%shown kept) (int+ (first (%shown kept)) 1))
        (%set-first! (%to-show kept) (int- (first (%to-show kept)) 1))
        (match
          ((int< (first kept) (%left s t0 started)) (%collect! kept))
          ((int< 0 (first (%to-show kept))) ())
          ((int< (int- (Heap count) (%live kept)) (%live kept))
            (%set-first! (%to-show kept) (first (%shown kept))))
          (#t (%collect! kept))))))

(def %play
  (fn (_ s figures animations seconds)
    (def total (%micros seconds))
    (unless (%stopped? s)
      ((fn (_ t0 back c kept)
         (do (%collect! kept)
             (%set-first! (rest kept) (Heap count))
             ((fn (self)
                ((fn (_ gone)
                   (do (%show-over! s c back animations
                         (if (int< gone total) (%smooth (f-div (float-of gone) (float-of total))) %one))
                       (%events! s)
                       (when (if (int< gone total) (if (%stopped? s) #f #t) #f)
                         (do (%tidy! s t0 gone kept)
                             (%pace! s t0 gone)
                             (self)))))
                 (%since t0))))))
       (Sys time-of-day)
       (%frame figures () %one (%width s) (%height s))
       (Canvas make (%width s) (%height s))
       (list 0 0 0 1)))
    (%after figures animations)))

(def %wait
  (fn (_ s figures seconds)
    (def total (%micros seconds))
    (unless (%stopped? s)
      ((fn (_ t0)
         (do (%show! s figures () %one)
             (Heap collect)
             ((fn (self)
                ((fn (_ gone)
                   (do (%events! s)
                       (when (if (int< gone total) (if (%stopped? s) #f #t) #f)
                         (do (%pace! s t0 gone)
                             (self)))))
                 (%since t0))))))
       (Sys time-of-day)))
    figures))

(def-class Scene ()
  (doc "Figures and animations drawn as frames, and played on a stage. A frame is a canvas, black behind, each figure on it in order and then each animation's figure at one progress. A stage shows frames through a front end, a class that answers Sdl's messages; play runs animations by the clock and answers the figures as they stand afterwards."
    (example "(do (import gfx/canvas) (import gfx/figure) (Canvas pixel (Scene frame (list (Figure fill (Figure square 4) (list 9 8 7))) () 0 8 8) 4 4))" "(9 8 7 255)")
    (see frame) (see play))
  (static
    (method smooth (self (param progress NUMBER "0 to 1"))
      (doc "Progress eased: slow away from 0 and slow into 1, 3p^2 - 2p^3."
        (returns FLOAT "0 to 1")
        (example "(import x/num/float/literal) (Scene smooth 0.5)" "0.5")
        (example "(import x/num/float/literal) (Scene smooth 0.25)" "0.15625"))
      (%smooth (float-of progress)))

    (method frame (self (param figures LIST "Figures, drawn first to last")
                        (param animations LIST "Animations, each drawn at PROGRESS after the figures")
                        (param progress NUMBER "0 to 1")
                        (param width INTEGER "The canvas's width in pixels")
                        (param height INTEGER "The canvas's height in pixels"))
      (doc "The frame: an opaque black canvas with the figures and the animations' figures drawn on it. Builds Shape's and Canvas's compiled loops first, where there is a JIT, as open does."
        (returns LIST "A canvas")
        (example "(do (import gfx/canvas) (import gfx/figure) (Canvas pixel (Scene frame () (list (Figure fade-out (Figure fill (Figure square 4) (list 200 100 50)))) 1 8 8) 4 4))" "(0 0 0 255)"))
      (do (Shape jit!)
          (Figure jit!)
          (Canvas jit!)
          (%frame figures animations progress width height)))

    (method after (self (param figures LIST "Figures")
                        (param animations LIST "Animations"))
      (doc "The figures as they stand once the animations are done: FIGURES, then each animation's figure at progress 1. It is what play answers."
        (returns LIST "Figures")
        (example "(do (import gfx/figure) (Figure bounds (first (Scene after () (list (Figure morph (Figure square 2) (Figure square 4)))))))" "(-2.0 -2.0 2.0 2.0)"))
      (%after figures animations))

    (method open (self (param front ANY "A front end's class: Sdl, Web or Linux")
                       (param title STRING "The window's title")
                       (param width INTEGER "The frame's width in pixels")
                       (param height INTEGER "The frame's height in pixels")
                       (param rate INTEGER "The most frames shown a second, 1 or more"))
      (doc "A stage: a window of FRONT's showing WIDTH x HEIGHT frames. Builds the compiled loops a play runs on first, where there is a JIT: Shape's, Figure's and Canvas's, and every kernel of Tensor's and Matrix's, which figures are moved by. That takes a few seconds once; left to themselves the kernels would each compile part way through a play."
        (returns LIST "(FRONT WINDOW WIDTH HEIGHT RATE STOPPED)")
        (sample "(do (import window/web) (Scene open Web \"scene\" 854 480 15))" "a stage, its page's address on stderr"))
      (do (Shape jit!)
          (Figure jit!)
          (Canvas jit!)
          (Tensor jit!)
          (Matrix jit!)
          (list front (front open title width height 1) width height rate (pair #f ()))))

    (method play (self (param stage LIST "A stage, from open")
                       (param figures LIST "Figures shown throughout")
                       (param animations LIST "Animations run together")
                       (param seconds NUMBER "How long they run"))
      (doc "Show frames of the figures and the animations for SECONDS, each frame at the share of the time gone, eased by smooth; the last frame is the animations' end. A window closed on the way stops the stage. On a stopped stage nothing is shown."
        (returns LIST "The figures afterwards, as after answers them")
        (sample "(Scene play stage () (list (Figure create (Figure circle 1))) 1)" "the circle, once it has been drawn over a second"))
      (%play stage figures animations seconds))

    (method wait (self (param stage LIST "A stage, from open")
                       (param figures LIST "Figures shown")
                       (param seconds NUMBER "How long to hold them"))
      (doc "Show the figures and hold them for SECONDS, reading the window's events meanwhile."
        (returns LIST "FIGURES")
        (sample "(Scene wait stage figures 0.5)" "figures, half a second on"))
      (%wait stage figures seconds))

    (method stopped? (self (param stage LIST "A stage, from open"))
      (doc "Whether the stage's window was closed while playing or waiting."
        (returns BOOL "#t once it was")
        (sample "(Scene stopped? stage)" "#f"))
      (%stopped? stage))

    (method close (self (param stage LIST "A stage, from open"))
      (doc "Close the stage's window."
        (returns ANY "nil")
        (sample "(Scene close stage)" "nil"))
      (do ((%front stage) close (%window stage))
          ()))))

(doc (provide gfx/scene Scene)
  "A scene's frames and its stage: (Scene frame figures animations progress width height) draws one frame; (Scene open front title width height rate) makes a stage on Sdl, Web or Linux, and play, wait and close run it."
  (example "(import x/num/float/literal) (Scene smooth 0.5)" "0.5"))
