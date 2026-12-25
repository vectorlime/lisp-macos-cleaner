;;;; Removable items and the search for projects.

(in-package :cleaner)

(defstruct item
  label
  path                                  ; NIL when it is not a file or directory
  (size 0)
  age                                   ; days, NIL when unknown
  (valid (constantly t))                ; re-checked right before removal
  busy                                  ; pgrep arguments that mean "in use", or :OPEN-FILES
  command                               ; removal command instead of rm
  marked                                ; chosen on the interactive screen
  hint)

(defun path-item (path &key (label (tidy path)) (valid (constantly t)) busy)
  (make-item :label label :path path :valid valid :busy busy))

(defun measure (items)
  "Fill in size and age, drop what is younger than --days, sort by size."
  (let ((measured
          (parallel-map (lambda (item)
                          (when (item-path item)
                            (setf (item-size item) (disk-size (item-path item))
                                  (item-age item) (age-in-days (item-path item))))
                          item)
                        items)))
    (sort (remove-if (lambda (item)
                       (and *days* (item-age item) (< (item-age item) *days*)))
                     measured)
          #'> :key #'item-size)))

(defparameter *skipped-directories*
  '("node_modules" ".git" "target" ".dart_tool" "Pods" ".venv" "venv" ".cxx"))

(defparameter *markers*
  '("Cargo.toml" "pubspec.yaml" "package.json" "pom.xml"
    "build.gradle" "build.gradle.kts" "settings.gradle" "settings.gradle.kts"
    "CMakeCache.txt" "meson-private" "build.zig" "nimcache"
    "__pycache__" ".pytest_cache" ".mypy_cache" ".ruff_cache"
    ".fvmrc" "fvm_config.json" ".nvmrc" ".node-version")
  "Names that tell what a project directory contains.")

(defun name-test (names)
  "Arguments of find that match any of NAMES."
  `("(" ,@(rest (loop for name in names append (list "-o" "-name" name))) ")"))

(defvar *marker-paths* :unknown)

(defun marker-paths (&rest names)
  "Paths under the roots whose last part is one of NAMES. The disk is read once."
  (when (eq *marker-paths* :unknown)
    (setf *marker-paths*
          (remove-duplicates
           (loop for root in *roots*
                 append (run "find" `(,root "-type" "d" ,@(name-test *skipped-directories*)
                                            "-prune" "-o" ,@(name-test *markers*) "-print")))
           :test #'string=)))
  (remove-if-not (lambda (path) (member (base-name path) names :test #'string=))
                 *marker-paths*))

(defun project-directories (&rest manifests)
  "Directories under the roots that contain any of MANIFESTS."
  (remove-duplicates (mapcar #'parent (apply #'marker-paths manifests)) :test #'string=))

(defun tracked-by-git-p (path)
  "True when git tracks files in PATH, or when git cannot tell."
  (multiple-value-bind (lines code)
      (run "env" (list "LC_ALL=C"       ; the message is matched below
                       "git" "-C" (parent path) "ls-files" "--" (base-name path))
           :merge-errors t)
    (if (zerop code)
        (and lines t)
        (notany (lambda (line) (search "not a git repository" line)) lines))))
