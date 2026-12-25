;;;; Build output inside projects.

(in-package :cleaner)

(defparameter *cargo-busy* '("-x" "cargo|rustc"))
(defparameter *flutter-busy* '("-f" "flutter_tools.snapshot.* (run|build|test|pub)"))
(defparameter *java-busy* '("-f" "GradleDaemon|GradleWrapperMain|plexus.classworlds"))

(defun directory-items (paths test busy)
  "Items for those PATHS that are untracked directories passing TEST."
  (flet ((valid-p (path)
           (and (eq (file-kind path) :directory)
                (funcall test path)
                (not (tracked-by-git-p path)))))
    (loop for path in paths
          when (valid-p path)
            collect (let ((path path))
                      (path-item path :busy busy :valid (lambda () (valid-p path)))))))

(defun output-paths (projects names)
  (loop for project in projects
        append (loop for name in names collect (join project name))))

(defun cargo-output-p (path)
  (and (eq (file-kind path) :directory)
       (or (file-kind (join path ".rustc_info.json"))
           (file-kind (join path "CACHEDIR.TAG")))))

(defun rust-items ()
  (directory-items
   (append (output-paths (project-directories "Cargo.toml") '("target"))
           ;; Build directories moved out of the project with CARGO_TARGET_DIR.
           (remove-if-not (lambda (path) (file-kind (join path ".rustc_info.json")))
                          (run "find" (list (home ".cache") "-mindepth" "1" "-maxdepth" "1"
                                            "-type" "d"))))
   #'cargo-output-p
   *cargo-busy*))

(defun flutter-items ()
  (directory-items (output-paths (project-directories "pubspec.yaml")
                                 '("build" ".dart_tool" "ios/Pods" "macos/Pods"
                                   "android/.gradle" "android/app/.cxx"))
                   (constantly t)
                   *flutter-busy*))

(defun quote-regex (text)
  (with-output-to-string (stream)
    (loop for char across text
          do (when (find char ".[]()*+?{}|^$\\") (write-char #\\ stream))
             (write-char char stream))))

(defun node-items ()
  (let ((items (directory-items (output-paths (project-directories "package.json")
                                              '("node_modules"))
                                (constantly t)
                                nil)))
    ;; Development servers run from inside node_modules.
    (dolist (item items items)
      (setf (item-busy item)
            (list "-f" (format nil "~a/|npm (install|ci)"
                               (quote-regex (item-path item))))))))

(defun flutter-android-p (project)
  "True for the android directory of a Flutter project and its modules."
  (or (file-kind (join (parent project) "pubspec.yaml"))
      (file-kind (join (parent (parent project)) "pubspec.yaml"))))

(defun java-items ()
  (directory-items
   (append (output-paths (remove-if #'flutter-android-p
                                    (project-directories
                                     "build.gradle" "build.gradle.kts"
                                     "settings.gradle" "settings.gradle.kts"))
                         '("build" ".gradle" ".kotlin" ".cxx"))
           (output-paths (project-directories "pom.xml") '("target")))
   ;; A project may have both pom.xml and Cargo.toml.
   (lambda (path) (not (cargo-output-p path)))
   *java-busy*))

(defun inside-any-p (path directories)
  (some (lambda (directory) (starts-with-p (join directory "") path)) directories))

(defun cpp-items ()
  "CMake and Meson build directories, whatever their names are."
  (let ((paths (project-directories "CMakeCache.txt" "meson-private")))
    (directory-items
     (remove-if (lambda (path) (inside-any-p path paths)) paths)
     ;; A build made right in the source directory cannot be removed as a whole.
     (lambda (path)
       (and (or (file-kind (join path "CMakeCache.txt"))
                (file-kind (join path "meson-private")))
            (not (file-kind (join path "CMakeLists.txt")))
            (not (file-kind (join path "meson.build")))))
     '("-x" "cmake|ninja|make|clang|meson"))))

(defun zig-items ()
  (directory-items (output-paths (project-directories "build.zig")
                                 '(".zig-cache" "zig-cache" "zig-out"))
                   (constantly t)
                   '("-x" "zig")))

(defun nim-items ()
  (directory-items (marker-paths "nimcache") (constantly t) '("-x" "nim|nimble")))

(defun python-items ()
  "Caches of Python and its tools; virtual environments are left alone."
  (directory-items (marker-paths "__pycache__" ".pytest_cache" ".mypy_cache" ".ruff_cache")
                   (lambda (path) (not (search "/site-packages/" path)))
                   nil))
