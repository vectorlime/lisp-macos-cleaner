;;;; Versions of Flutter, Rust and Node.js that no project asks for.

(in-package :cleaner)

(defun flutter-version-items ()
  (let* ((versions (home "fvm/versions"))
         (configs (marker-paths ".fvmrc" "fvm_config.json"))
         (text (format nil "~{~a~%~}"
                       (loop for path in configs append (run "cat" (list path))))))
    (when (file-kind versions)
      (loop for path in (run "find" (list versions "-mindepth" "1" "-maxdepth" "1"
                                          "-type" "d"))
            unless (search (format nil "\"~a\"" (base-name path)) text)
              collect (path-item path :busy *flutter-busy*)))))

(defun file-lines (paths)
  (loop for path in paths append (run "cat" (list path))))

(defun rust-channel (toolchain)
  "\"nightly\" from \"nightly-aarch64-apple-darwin\"."
  (let ((host (or (search "-aarch64-" toolchain) (search "-x86_64-" toolchain))))
    (subseq toolchain 0 host)))

(defun rust-toolchain-items ()
  (when (installed-p "rustup")
    (let ((overrides (run "rustup" '("override" "list"))))
      (loop for line in (run "rustup" '("toolchain" "list"))
            for name = (first (split #\Space line))
            for path = (home (format nil ".rustup/toolchains/~a" name))
            ;; "(default)" and "(active)" follow the name of those in use. Linked
            ;; toolchains are symlinks and take no space here.
            when (and (not (find #\( line))
                      (eq (file-kind path) :directory)
                      (notany (lambda (override) (search name override)) overrides)
                      (not (mentioned-p
                            (format nil "(channel *= *[\"']|^|[+])~a([^a-z0-9.-]|$)"
                                    (quote-regex (rust-channel name)))
                            '("rust-toolchain" "rust-toolchain.toml")))
                      (not (mentioned-p
                            (format nil "([+]|--toolchain[ =])~a([^a-z0-9.-]|$)"
                                    (quote-regex (rust-channel name)))
                            '("*.sh" "*.md" "*.yml" "*.yaml" "*.toml"
                              "package.json" "tasks.json" "launch.json"
                              "Makefile" "justfile" "Dockerfile*"))))
              collect (let ((item (path-item path :busy '("-x" "cargo|rustc|rust-analyzer"))))
                        (setf (item-command item)
                              (list "rustup" "toolchain" "uninstall" name))
                        item)))))

(defun node-version-items ()
  (let* ((root (home ".nvm/versions/node"))
         (requests (remove "" (mapcar (lambda (line) (string-trim " v" line))
                                      (file-lines
                                       (cons (home ".nvm/alias/default")
                                             (marker-paths ".nvmrc" ".node-version"))))
                           :test #'string=)))
    ;; Names such as "lts/*" cannot be matched to a version here, so keep everything.
    (when (every (lambda (request) (digit-char-p (char request 0))) requests)
      (loop for path in (outdated (subdirectories root) #'path-version)
            for version = (path-version path)
            unless (or (some (lambda (request)
                               (let ((end (mismatch (version-numbers request) version)))
                                 (or (null end)
                                     (= end (length (version-numbers request))))))
                             requests)
                       (mentioned-p (format nil "\"node\" *: *\"([^\"]*[^0-9.\"])?~d[^0-9]"
                                            (first version))
                                    '("package.json")))
              collect (path-item path :busy (list "-f" (format nil "~a/"
                                                               (quote-regex path))))))))

(defun sdk-items ()
  (append (flutter-version-items) (rust-toolchain-items) (node-version-items)))
