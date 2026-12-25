;;;; Things downloaded from the network: models and packages.

(in-package :cleaner)

(defun manifest-size (path)
  "Sum of all layer sizes in an ollama manifest."
  (with-open-file (stream (sb-ext:parse-native-namestring path) :external-format :utf-8)
    (loop with key = "\"size\":"
          for line = (read-line stream nil)
          while line
          sum (loop for start = (search key line) then (search key line :start2 (1+ start))
                    while start
                    sum (parse-integer line :start (+ start (length key))
                                            :junk-allowed t)))))

(defun ollama-name (relative)
  (destructuring-bind (host owner &rest rest) (split #\/ relative)
    (let ((name (format nil "~{~a~^/~}:~a" (butlast rest) (first (last rest)))))
      (cond ((string/= host "registry.ollama.ai") (format nil "~a/~a/~a" host owner name))
            ((string/= owner "library") (format nil "~a/~a" owner name))
            (t name)))))

(defun model-items ()
  (let ((manifests (home ".ollama/models/manifests")))
    (append
     (when (and (file-kind manifests) (installed-p "ollama"))
       (loop for path in (run "find" (list manifests "-type" "f" "-not" "-name" ".*"))
             for name = (ollama-name (subseq path (1+ (length manifests))))
             collect (make-item :label (format nil "ollama ~a" name)
                                :size (manifest-size path)
                                :age (age-in-days path)
                                :command (list "ollama" "rm" name)
                                :hint :ollama-hint)))
     (mapcar #'path-item
             (append
              (run "find" (list (home ".cache/huggingface/hub") "-mindepth" "1" "-maxdepth" "1"
                                "-type" "d" "-name" "models--*"))
              (run "find" (list (home "Models") "-type" "f" "-size" "+50M"
                                "(" "-name" "*.gguf" "-o" "-name" "*.safetensors"
                                "-o" "-name" "*.ckpt" "-o" "-name" "*.onnx" ")")))))))

(defparameter *caches*
  `((".npm/_cacache" "-f" "npm (install|ci|i|exec)")
    ("Library/Caches/Yarn" "-f" "yarn")
    (".bun/install/cache" "-x" "bun")
    ("Library/Caches/node-gyp" "-f" "node-gyp")
    (".cache/puppeteer" "-f" "\\.cache/puppeteer/")
    (".cache/uv" "-x" "uv")
    ("Library/Caches/pip" "-f" "pip.* (install|download|wheel)")
    (".gradle/caches" ,@*java-busy*)
    (".m2/repository" ,@*java-busy*)
    (".cargo/registry/cache" ,@*cargo-busy*)
    (".cargo/registry/src" ,@*cargo-busy*)
    (".pub-cache/hosted" ,@*flutter-busy*)
    ("Library/Caches/go-build" "-x" "go|gopls")
    ("go/pkg/mod" "-x" "go|gopls")
    (".cache/zig" "-x" "zig")
    (".cache/nim" "-x" "nim|nimble")
    ("Library/Caches/ccache" "-x" "ccache")
    (".cache/ccache" "-x" "ccache")
    ("Library/Caches/Homebrew" "-f" "Homebrew/brew.rb")
    ("Library/Developer/Xcode/DerivedData" "-x" "Xcode|xcodebuild"))
  "Directories under home and the pgrep arguments that mean they are in use.")

(defun downloadable-p (path)
  "False for a Maven repository with artifacts that were built on this machine."
  (or (not (string= path (home ".m2/repository")))
      (null (run "find" (list path "-name" "maven-metadata-local.xml")))))

(defun cache-items ()
  (loop for (relative . busy) in *caches*
        for path = (home relative)
        when (and (eq (file-kind path) :directory) (downloadable-p path))
          collect (let* ((path path)
                         (item (path-item path :busy busy
                                               :valid (lambda () (downloadable-p path)))))
                    ;; Go makes its modules read-only, which stops a plain rm.
                    (when (string= relative "go/pkg/mod")
                      (setf (item-command item)
                            (list "/bin/sh" "-c" "chmod -R u+w \"$1\" && rm -rf -- \"$1\""
                                  "sh" path)))
                    item)))
