;;;; Access to the messages of the chosen language.

(in-package :cleaner)

(defvar *messages* *english*)

(defun translation (key)
  (or (getf *messages* key) (error "No message ~s" key)))

(defun msg (key &rest args)
  (apply #'format nil (translation key) args))

(defun say (key &rest args)
  (write-string (apply #'msg key args))
  (finish-output))

(define-condition user-error (error)
  ((text :initarg :text :reader user-error-text))
  (:report (lambda (condition stream)
             (write-string (user-error-text condition) stream))))

(defun fail (key &rest args)
  (error 'user-error :text (apply #'msg key args)))
