;;;; Interactive screen.

(in-package :cleaner)

(defstruct section category items open)

(defun escape (control)
  "Send the terminal control sequence CONTROL."
  (format t "~c[~a" (code-char 27) control))

(defun call-with-screen (function)
  "Call FUNCTION with unbuffered silent input on the alternate screen."
  (let ((saved (sb-posix:tcgetattr 0))
        (raw (sb-posix:tcgetattr 0)))
    (setf (sb-posix:termios-lflag raw)
          (logandc2 (sb-posix:termios-lflag raw)
                    (logior sb-posix:icanon sb-posix:echo sb-posix:isig)))
    ;; A read returns after 0.1 s even without input, which tells a lone Esc
    ;; from an arrow key and lets the screen follow window resizes.
    (setf (aref (sb-posix:termios-cc raw) sb-posix:vmin) 0
          (aref (sb-posix:termios-cc raw) sb-posix:vtime) 1)
    (unwind-protect
         (progn
           (sb-posix:tcsetattr 0 sb-posix:tcsaflush raw)
           (escape "?1049h")
           (escape "?25l")
           (funcall function))
      (escape "?25h")
      (escape "?1049l")
      (finish-output)
      (sb-posix:tcsetattr 0 sb-posix:tcsaflush saved))))

(defun read-keys ()
  "Keys pressed within 0.1 s, as a list of keywords."
  (let ((buffer (make-array 64 :element-type '(unsigned-byte 8)))
        (count 0)
        (index 0))
    (labels ((fill-buffer ()
               (setf index 0
                     count (sb-sys:with-pinned-objects (buffer)
                             (sb-posix:read 0 (sb-sys:vector-sap buffer)
                                            (length buffer)))))
             (next ()
               (when (< index count)
                 (prog1 (aref buffer index) (incf index))))
             (next-in-sequence ()       ; the rest may not have been read yet
               (when (= index count) (fill-buffer))
               (next)))
      (fill-buffer)
      (loop for byte = (next)
            while byte
            collect (case byte
                      ((3 113) :quit)   ; Ctrl-C, q
                      ((10 13) :enter)
                      (32 :space)
                      (27 (if (member (next-in-sequence) '(91 79)) ; "[" or "O"
                              (case (next-in-sequence)
                                (65 :up) (66 :down) (67 :right) (68 :left)
                                (t :unknown))
                              :quit))
                      (t :unknown))))))

(defun screen-size ()
  "Rows and columns of the terminal."
  (let* ((process (sb-ext:run-program "/bin/stty" '("size") :input t :output :stream))
         (line (read-line (sb-ext:process-output process))))
    (sb-ext:process-close process)
    (destructuring-bind (rows columns) (mapcar #'parse-integer (split #\Space line))
      ;; Some terminals report 0x0 until they are laid out.
      (if (or (zerop rows) (zerop columns)) (values 24 80) (values rows columns)))))

(defun fit (text width)
  (if (<= (length text) width) text (subseq text 0 (max 0 width))))

(defun fit-end (text width)
  "TEXT padded to WIDTH, or its tail when it is longer."
  (if (<= (length text) width)
      (format nil "~va" width text)
      (format nil "…~a" (subseq text (- (length text) (max 0 (1- width)))))))

(defun visible-rows (sections)
  "Sections and the items of open sections, as (section . item-or-nil)."
  (loop for section in sections
        collect (cons section nil)
        when (section-open section)
          append (loop for item in (section-items section) collect (cons section item))))

(defun marked-items (section) (remove-if-not #'item-marked (section-items section)))

(defun row-text (row columns)
  (destructuring-bind (section . item) row
    (if item
        (format nil "     [~a] ~a ~9@a ~8@a "
                (if (item-marked item) "x" " ")
                (fit-end (item-label item) (max 10 (- columns 29)))
                (human-size (item-size item)) (age-text item))
        (let ((marked (length (marked-items section)))
              (items (section-items section)))
          (format nil " ~a [~a] ~a ~9@a ~8@a "
                  (if (section-open section) "▾" "▸")
                  (cond ((zerop marked) " ") ((= marked (length items)) "x") (t "~"))
                  (fit-end (category-title (section-category section))
                           (max 10 (- columns 27)))
                  (human-size (total-size items)) "")))))

(defun draw (sections rows cursor top height columns free note)
  (let ((marked (loop for section in sections append (marked-items section))))
    (flet ((line (text &optional selected)
             (when selected (escape "7m"))
             (write-string (fit text columns))
             (when selected (escape "0m"))
             (escape "K")
             (terpri)))
      (escape "H")
      (line (msg :title (human-size free)))
      (line "")
      (loop for index from top below (+ top height)
            for row = (nth index rows)
            do (line (if row (row-text row columns) "") (= index cursor)))
      (line "")
      (line (or note (msg :selected (length marked) (human-size (total-size marked)))))
      (write-string (fit (msg :keys) columns))
      (escape "J")
      (finish-output))))

(defun toggle (row)
  "Flip the mark on ROW and return a note when that is not possible."
  (destructuring-bind (section . item) row
    (cond (item (setf (item-marked item) (not (item-marked item))) nil)
          ((category-option (section-category section) :mark-each) (msg :only-one-by-one))
          (t (let ((mark (notevery #'item-marked (section-items section))))
               (dolist (each (section-items section)) (setf (item-marked each) mark)))
             nil))))

(defun choose (sections)
  "Let the user mark items. Return true to remove them, NIL to quit."
  (let ((cursor 0) (top 0) (note nil) (free (free-space)))
    (loop
      (multiple-value-bind (lines columns) (screen-size)
        (let* ((rows (visible-rows sections))
               (height (max 1 (- lines 5))))
          (setf top (max 0 (min top cursor (- (length rows) 1)) (- cursor height -1)))
          (draw sections rows cursor top height columns free note)))
      ;; Without input, redraw about once a second to follow window resizes.
      (dolist (key (loop repeat 10 for keys = (read-keys) until keys
                         finally (return keys)))
        (let* ((rows (visible-rows sections))
               (row (nth cursor rows))
               (section (car row)))
          (setf note nil)
          (case key
            (:quit (return-from choose nil))
            (:up (setf cursor (max 0 (1- cursor))))
            (:down (setf cursor (min (1- (length rows)) (1+ cursor))))
            (:right (setf (section-open section) t))
            (:left (setf (section-open section) nil
                         cursor (position section rows :key #'car)))
            (:space (setf note (toggle row)))
            (:enter (if (some #'marked-items sections)
                        (return-from choose t)
                        (setf note (msg :nothing-selected))))))))))

(defun interactive ()
  "Run the interactive screen and return the exit code."
  (print-banner (nth-value 1 (screen-size)))
  (announce-search)
  (let ((sections (loop for category in *categories*
                        do (say :searching (category-title category))
                        collect (make-section :category category
                                              :items (find-items category)))))
    (loop
      (unless (call-with-screen (lambda () (choose sections)))
        (return 0))
      (say :to-delete)
      (let ((chosen (remove-if-not #'marked-items sections)))
        (dolist (section chosen)
          (print-items (section-category section) (marked-items section)))
        (terpri)
        ;; Declining returns to the screen with the marks intact.
        (when (confirm :confirm-all)
          (return
            (call-reporting-space
             (lambda ()
               (every #'identity
                      (loop for section in chosen
                            collect (remove-items (marked-items section))))))))))))
