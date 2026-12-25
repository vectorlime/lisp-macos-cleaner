;;;; Processes, files and formatting.

(in-package :cleaner)

(defun run (program args &key merge-errors)
  "Run PROGRAM and return its output lines and exit code."
  (let ((process (sb-ext:run-program program args
                                     :search t :wait nil :input nil
                                     :output :stream :external-format :utf-8
                                     :error (when merge-errors :output))))
    (unwind-protect
         (let ((lines (loop for line = (read-line (sb-ext:process-output process) nil)
                            while line collect line)))
           (sb-ext:process-wait process)
           (values lines (sb-ext:process-exit-code process)))
      (when (sb-ext:process-alive-p process)
        (sb-ext:process-kill process sb-posix:sigterm))
      (sb-ext:process-close process))))

(defun installed-p (program)
  (zerop (nth-value 1 (run "/usr/bin/which" (list program)))))

(defun file-kind (path)
  "Kind of PATH itself, without following symlinks; NIL when it does not exist."
  (handler-case
      (let ((format (logand (sb-posix:stat-mode (sb-posix:lstat path)) sb-posix:s-ifmt)))
        (cond ((= format sb-posix:s-ifdir) :directory)
              ((= format sb-posix:s-ifreg) :file)
              (t :other)))
    (sb-posix:syscall-error (condition)
      (if (member (sb-posix:syscall-errno condition)
                  (list sb-posix:enoent sb-posix:enotdir))
          nil
          (error condition)))))

(defun starts-with-p (prefix string)
  (let ((end (mismatch prefix string)))
    (or (null end) (= end (length prefix)))))

(defun split (separator string)
  (loop for start = 0 then (1+ end)
        for end = (position separator string :start start)
        collect (subseq string start end)
        while end))

(defun parent (path) (subseq path 0 (position #\/ path :from-end t)))
(defun base-name (path) (subseq path (1+ (position #\/ path :from-end t))))
(defun join (directory name) (concatenate 'string directory "/" name))

(defun real-directory (path)
  "Canonical name of directory PATH without a trailing slash."
  (let ((found (probe-file (sb-ext:parse-native-namestring path))))
    (unless (and found
                 (eq (file-kind (string-right-trim "/" (sb-ext:native-namestring found)))
                     :directory))
      (fail :bad-root path))
    (string-right-trim "/" (sb-ext:native-namestring found))))

(defparameter *home* (real-directory (sb-ext:posix-getenv "HOME")))
(defvar *roots* '())
(defvar *days* nil)

(defun home (relative) (join *home* relative))

(defun tidy (path)
  (if (starts-with-p (join *home* "") path)
      (concatenate 'string "~" (subseq path (length *home*)))
      path))

(defun disk-size (path)
  (let ((line (first (run "du" (list "-sk" path)))))
    (if line (* 1024 (parse-integer line :junk-allowed t)) 0)))

(defun age-in-days (path)
  "Days since the last change in the top levels of PATH."
  (let ((times (mapcar #'parse-integer
                       (run "find" (list path "-maxdepth" "2"
                                         "-exec" "stat" "-f" "%m" "{}" "+"))))
        (now (- (get-universal-time) (encode-universal-time 0 0 0 1 1 1970 0))))
    (if times (max 0 (floor (- now (reduce #'max times)) 86400)) 0)))

(defun days-since (text)
  "Days since a date such as \"2026-12-09 21:29:30 +0000 UTC\"."
  (destructuring-bind (year month day)
      (mapcar #'parse-integer (split #\- (subseq text 0 10)))
    (floor (- (get-universal-time) (encode-universal-time 0 0 0 day month year 0)) 86400)))

(defun human-size (bytes)
  (loop for unit on (translation :units)
        for value = (float bytes) then (/ value 1024)
        when (or (< value 1024) (null (rest unit)))
          return (format nil "~,1f ~a" value (first unit))))

(defun parallel-map (function items &key (workers 4))
  "Map FUNCTION over ITEMS with a few threads, keeping the order."
  (let* ((input (coerce items 'vector))
         (output (make-array (length input)))
         (next (list 0)))
    (flet ((work ()
             (loop for index = (sb-ext:atomic-incf (car next))
                   while (< index (length input))
                   do (setf (aref output index) (funcall function (aref input index))))))
      (mapc #'sb-thread:join-thread
            (loop repeat (min workers (length input))
                  collect (sb-thread:make-thread #'work))))
    (coerce output 'list)))

(defun user-language ()
  "Locale of the terminal, or the macOS language when the terminal sets none."
  (or (loop for name in '("LC_ALL" "LC_MESSAGES" "LANG")
            for value = (sb-ext:posix-getenv name)
            when (plusp (length value))
              return (unless (member (first (split #\. value)) '("C" "POSIX")
                                     :test #'string=)
                       value))
      (first (run "defaults" '("read" "-g" "AppleLocale")))
      "en"))
