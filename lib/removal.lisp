;;;; Report and removal.

(in-package :cleaner)

(defun age-text (item)
  (if (item-age item) (msg :days (item-age item)) ""))

(defun total-size (items) (reduce #'+ items :key #'item-size))

(defun print-items (category items)
  (format t "~%~a [~a]~%" (category-title category) (first category))
  (dolist (item items)
    (say :row (human-size (item-size item)) (age-text item) (item-label item)))
  (if items
      (say :subtotal (human-size (total-size items)))
      (say :nothing))
  (when (and items (string= (first category) "containers"))
    (say :shared-layers))
  (when (and items (null *roots*)
             (member (first category) '("sdk" "android") :test #'string=))
    (say :unchecked)))

(defun report (category)
  "Print what was found in CATEGORY and return the items."
  (let ((items (find-items category)))
    (print-items category items)
    items))

(defun confirm (key &rest args)
  (apply #'say key args)
  (let ((answer (read-line *standard-input* nil "")))
    (member (string-trim " " answer) '("y" "Y" "д" "Д") :test #'string=)))

(defun removable-path-p (path)
  "Only real files and directories at least two levels below home or below a root."
  (and (member (file-kind path) '(:directory :file))
       (notany (lambda (part) (member part '("" "." "..") :test #'string=))
               (rest (split #\/ path)))
       (or (some (lambda (root) (starts-with-p (join root "") path)) *roots*)
           (and (starts-with-p (join *home* "") path)
                (find #\/ path :start (1+ (length (join *home* ""))))))))

(defun busy-p (item)
  "True when a program using ITEM is running, or when pgrep cannot tell."
  (let ((busy (item-busy item)))
    (cond ((null busy) nil)
          ((eq busy :open-files) (run "lsof" (list "-t" "+D" (item-path item))))
          (t (/= 1 (nth-value 1 (run "pgrep" busy)))))))

(defun remove-item (item)
  "Remove ITEM and return true on success."
  (let ((path (item-path item)))
    (cond ((busy-p item) (say :busy (item-label item)) nil)
          ((not (and (or (null path) (removable-path-p path))
                     (funcall (item-valid item))))
           (say :changed (item-label item))
           nil)
          (t
           (let ((command (or (item-command item) (list "/bin/rm" "-rf" "--" path))))
             (multiple-value-bind (lines code)
                 (run (first command) (rest command) :merge-errors t)
               (cond ((zerop code) (say :deleted (item-label item)) t)
                     (t (say :failed (item-label item)
                             (if (item-hint item)
                                 (format nil "~a (~a)" (first lines) (msg (item-hint item)))
                                 (first lines)))
                        nil))))))))

(defun free-space ()
  (* 1024 (parse-integer
           (fourth (remove "" (split #\Space (second (run "df" (list "-k" *home*))))
                           :test #'string=)))))

(defun remove-items (items)
  "Remove ITEMS and return true when nothing failed or was skipped."
  (let ((results (mapcar #'remove-item items)))
    (when (some (lambda (item removed)
                  (and removed (equal (first (item-command item)) "podman")))
                items results)
      (say :podman-hint))
    (every #'identity results)))

(defun clean (category yes)
  "Clean CATEGORY and return true when nothing failed or was skipped."
  (let ((items (report category)))
    (remove-items
     (cond ((null items) '())
           ((category-option category :ask-each)
            (remove-if-not (lambda (item)
                             (confirm :confirm-one (item-label item)
                                      (human-size (item-size item))))
                           items))
           ((or yes (confirm :confirm-all)) items)))))

(defun call-reporting-space (function)
  "Call FUNCTION, print free space before and after, return the exit code."
  (let* ((before (free-space))
         (success (funcall function)))
    (say :freed (human-size before) (human-size (free-space)))
    (if success 0 1)))
