;;;; The list of categories.

(in-package :cleaner)

(defparameter *categories*
  ;; name, finder; :ASK-EACH - "clean" confirms every item separately,
  ;; :MARK-EACH - the interactive screen does not mark the whole category at once
  '(("rust" rust-items)
    ("flutter" flutter-items)
    ("node" node-items)
    ("java" java-items)
    ("cpp" cpp-items)
    ("zig" zig-items)
    ("nim" nim-items)
    ("python" python-items)
    ("containers" container-items)
    ("models" model-items :ask-each t :mark-each t)
    ("caches" cache-items)
    ("sdk" sdk-items :ask-each t)
    ("xcode" xcode-items :ask-each t)
    ("android" android-items :ask-each t)
    ("apps" application-items)
    ("browsers" browser-items :ask-each t)
    ("trash" trash-items)
    ("files" personal-items :ask-each t :mark-each t)))

(defun category-option (category option) (getf (cddr category) option))

(defun category-title (category)
  (msg (intern (string-upcase (first category)) :keyword)))

(defun find-items (category) (measure (funcall (second category))))
