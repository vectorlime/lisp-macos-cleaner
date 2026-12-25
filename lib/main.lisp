;;;; Command line.

(in-package :cleaner)

(defparameter *languages* `(("en" . ,*english*) ("ru" . ,*russian*)))

(defun choose-language (code)
  (setf *messages* (cdr (or (assoc code *languages* :test #'string=)
                            (fail :bad-lang (mapcar #'car *languages*))))))

(defun default-roots ()
  "~/Projects, or nothing when it does not exist: the other categories still work."
  (let ((path (home "Projects")))
    (when (probe-file (sb-ext:parse-native-namestring path))
      (list (real-directory path)))))

(defun announce-search ()
  (say :scanning)
  (unless *roots* (say :no-projects)))

(defun parse-arguments (arguments)
  "Return the mode, the chosen categories and the --yes flag."
  (let ((mode nil) (names '()) (roots '()) (yes nil))
    (loop while arguments
          for argument = (pop arguments)
          do (flet ((value ()
                      (if arguments (pop arguments) (fail :no-value argument))))
               (cond ((member argument '("--help" "-h") :test #'string=) (setf mode :help))
                     ((string= argument "--version") (setf mode :version))
                     ((string= argument "--yes") (setf yes t))
                     ((string= argument "--root") (push (real-directory (value)) roots))
                     ((string= argument "--lang") (choose-language (value)))
                     ((string= argument "--days")
                      (let ((text (value)))
                        (unless (and (plusp (length text)) (every #'digit-char-p text))
                          (fail :bad-days))
                        (setf *days* (parse-integer text))))
                     ((and (string= argument "clean") (null mode)) (setf mode :clean))
                     ((and (string= argument "scan") (null mode)) (setf mode :scan))
                     ((assoc argument *categories* :test #'string=) (push argument names))
                     (t (fail :unknown argument)))))
    (when (and (eq mode :clean) (null names)) (fail :need-category))
    (unless (member mode '(:help :version))
      (setf *roots* (or (nreverse roots) (default-roots))))
    (values (cond (mode)
                  ;; The screen needs a terminal; piped output gets the report.
                  ((or names
                       (not (interactive-stream-p *standard-input*))
                       (not (interactive-stream-p *standard-output*)))
                   :scan)
                  (t :interactive))
            (if names
                (remove-if-not (lambda (category)
                                 (member (first category) names :test #'string=))
                               *categories*)
                *categories*)
            yes)))

(defun main (arguments)
  "Run the program and return its exit code."
  (let ((locale (user-language)))
    (choose-language (or (car (find-if (lambda (language) (starts-with-p (car language) locale))
                                       *languages*))
                         "en")))
  (multiple-value-bind (mode categories yes) (parse-arguments arguments)
    (ecase mode
      (:help (say :usage) (terpri) 0)
      (:version (format t "~a v~a~%" *name* *version*) 0)
      (:scan
       (announce-search)
       (say :total (human-size (loop for category in categories
                                     sum (total-size (report category)))))
       0)
      (:clean
       (announce-search)
       (call-reporting-space
        (lambda ()
          (every #'identity
                 (loop for category in categories collect (clean category yes))))))
      (:interactive (interactive)))))
