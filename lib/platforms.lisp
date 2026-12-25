;;;; Outdated parts of Xcode and the Android SDK, old simulators and emulators.

(in-package :cleaner)

(defun version-numbers (text)
  "Numbers in TEXT: \"android-37.0\" gives (37 0)."
  (loop with start = 0
        for begin = (position-if #'digit-char-p text :start start)
        while begin
        collect (multiple-value-bind (number end)
                    (parse-integer text :start begin :junk-allowed t)
                  (setf start end)
                  number)))

(defun older-p (first second)
  "True when the version numbers FIRST come before SECOND."
  (let ((difference (mismatch first second)))
    (and difference
         (< difference (length second))
         (or (= difference (length first))
             (< (nth difference first) (nth difference second))))))

(defun outdated (things version)
  "THINGS older than the newest one, by the numbers that VERSION returns."
  (remove-if-not (lambda (thing)
                   (some (lambda (other)
                           (older-p (funcall version thing) (funcall version other)))
                         things))
                 things))

(defun subdirectories (path)
  (run "find" (list path "-mindepth" "1" "-maxdepth" "1" "-type" "d")))

(defun path-version (path) (version-numbers (base-name path)))

;;; --- Xcode ------------------------------------------------------------------

(defparameter *xcode-busy* '("-x" "Xcode|xcodebuild|Simulator"))

(defun json-field (line name)
  "Value of field NAME when LINE of pretty-printed JSON holds it, else NIL."
  (let ((start (search (format nil "\"~a\" : " name) line)))
    (when start
      (string-trim "\", " (subseq line (+ start (length name) 5))))))

(defun simulator-runtimes ()
  "Installed simulator systems as property lists."
  (let ((runtimes '()))
    (multiple-value-bind (lines code) (run "xcrun" '("simctl" "runtime" "list" "-j"))
      (when (zerop code)
        (dolist (line lines)
          (when (and (starts-with-p "  \"" line) (search "\" : {" line))
            (push '() runtimes))
          (loop for (key name) in '((:id "identifier") (:size "sizeBytes")
                                    (:version "version") (:used "lastUsedAt")
                                    (:deletable "deletable") (:runtime "runtimeIdentifier"))
                for value = (json-field line name)
                when value do (setf (getf (first runtimes) key) value)))))
    ;; An incomplete entry means that the format is not the expected one.
    (remove-if-not (lambda (runtime)
                     (and (getf runtime :id) (getf runtime :size) (getf runtime :version)
                          (getf runtime :runtime)
                          (equal (getf runtime :deletable) "true")))
                   runtimes)))

(defun runtime-platform (runtime)
  "\"iOS\" from \"com.apple.CoreSimulator.SimRuntime.iOS-26-5\"."
  (let ((identifier (getf runtime :runtime)))
    (first (split #\- (subseq identifier (1+ (position #\. identifier :from-end t)))))))

(defun runtime-items ()
  (let ((runtimes (simulator-runtimes)))
    (loop for platform in (remove-duplicates (mapcar #'runtime-platform runtimes)
                                             :test #'string=)
          append (loop for runtime in (outdated
                                       (remove platform runtimes :key #'runtime-platform
                                                                 :test-not #'string=)
                                       (lambda (runtime)
                                         (version-numbers (getf runtime :version))))
                       for used = (getf runtime :used)
                       collect (make-item
                                :label (msg :runtime platform (getf runtime :version))
                                :size (parse-integer (getf runtime :size))
                                :age (when used (days-since used))
                                :busy *xcode-busy*
                                :command (list "xcrun" "simctl" "runtime" "delete"
                                               (getf runtime :id)))))))

(defun device-id (line)
  "Identifier of the simulator described by LINE of simctl, or NIL."
  (find-if (lambda (part) (and (= (length part) 36) (= (count #\- part) 4)))
           (split #\( (substitute #\( #\) line))))

(defun device-items ()
  "Simulators whose system is no longer installed."
  (loop for line in (run "xcrun" '("simctl" "list" "devices" "unavailable"))
        for id = (device-id line)
        for path = (when id
                     (home (format nil "Library/Developer/CoreSimulator/Devices/~a" id)))
        when (and path (eq (file-kind path) :directory))
          collect (let ((item (path-item
                               path
                               :label (msg :simulator
                                           (string-trim " (" (subseq line 0 (search id line))))
                               :busy *xcode-busy*)))
                    (setf (item-command item) (list "xcrun" "simctl" "delete" id))
                    item)))

(defun device-support-version (path)
  "System version in names like \"iPhone18,2 27.2.1 (24B156)\" and \"17.0 (21A329)\"."
  (version-numbers
   (or (find-if (lambda (word) (and (digit-char-p (char word 0)) (find #\. word)))
                (remove "" (split #\Space (base-name path)) :test #'string=))
       "")))

(defun xcode-items ()
  (append
   ;; Debug files of connected devices, one directory for each system version.
   (loop for platform in '("iOS" "watchOS" "tvOS" "visionOS")
         append (loop for path in (outdated
                                   (subdirectories
                                    (home (format nil "Library/Developer/Xcode/~a DeviceSupport"
                                                  platform)))
                                   #'device-support-version)
                      collect (path-item path :busy *xcode-busy*)))
   ;; Without developer tools xcrun would offer to install them.
   (when (zerop (nth-value 1 (run "xcode-select" '("-p"))))
     (append (runtime-items) (device-items)))))

;;; --- Android ----------------------------------------------------------------

(defparameter *unused-emulator-days* 30)

(defun flutter-gradle-directories ()
  "Build scripts of installed Flutter versions; they choose SDK versions for projects."
  (let ((flutter (first (run "/usr/bin/which" '("flutter")))))
    (remove-if-not
     #'file-kind
     (mapcar (lambda (sdk) (join sdk "packages/flutter_tools/gradle"))
             (append (subdirectories (home "fvm/versions"))
                     (when flutter
                       (list (parent (parent (sb-ext:native-namestring
                                              (probe-file
                                               (sb-ext:parse-native-namestring
                                                flutter))))))))))))

(defun mentioned-p (pattern files)
  "True when the regular expression PATTERN matches in build FILES of projects or
Flutter, or when that cannot be checked."
  (let ((paths (append *roots* (flutter-gradle-directories))))
    ;; Without paths grep would search the current directory.
    (and paths
         (/= 1 (nth-value
                1 (run "env" `("LC_ALL=C" "grep" "-rqsiE" ; bytes are several times faster
                               ,@(loop for name in files
                                       collect (format nil "--include=~a" name))
                               ,@(loop for name in *skipped-directories*
                                       collect (format nil "--exclude-dir=~a" name))
                               "--exclude-dir=build"
                               "-e" ,pattern "--"
                               ,@paths)))))))

(defparameter *gradle-files*
  '("*.gradle" "*.kts" "*.kt" "*.groovy" "*.versions.toml" "*.properties" "*.yml" "*.yaml"))

(defun component-needed-p (path)
  "True when a project mentions the version of the SDK component at PATH."
  (let ((name (base-name path)))
    (if (starts-with-p "android-" name)
        ;; A bare number says nothing, so look for "compileSdk = 35" and the like.
        ;; Projects write 37 for android-37.0 as well.
        (mentioned-p (format nil "(sdk|release|android).*[^0-9.](~a|~d)([^0-9]|$)"
                             (quote-regex (second (split #\- name)))
                             (first (version-numbers name)))
                     *gradle-files*)
        (mentioned-p (format nil "(^|[^0-9.])~a([^0-9]|$)" (quote-regex name))
                     (list* "*.sh" *gradle-files*)))))

(defun emulator-items ()
  (loop for path in (run "find" (list (home ".android/avd") "-mindepth" "1" "-maxdepth" "1"
                                      "-type" "d" "-name" "*.avd"))
        for name = (subseq path 0 (- (length path) (length ".avd")))
        when (>= (age-in-days path) (or *days* *unused-emulator-days*))
          collect (let ((item (path-item path :label (msg :emulator (base-name name))
                                              :busy '("-f" "qemu-system"))))
                    (setf (item-command item)
                          (list "/bin/rm" "-rf" "--" path
                                (concatenate 'string name ".ini")))
                    item)))

(defun system-image-items (sdk)
  "Emulator systems that no emulator refers to."
  (flet ((used-p (path)
           ;; Checked again before removal: an emulator may have been created.
           (let ((relative (subseq path (1+ (length sdk)))))
             (some (lambda (line) (search relative line))
                   (run "find" (list (home ".android/avd") "-name" "config.ini"
                                     "-exec" "cat" "{}" "+"))))))
    (loop for path in (run "find" (list (join sdk "system-images") "-mindepth" "3"
                                        "-maxdepth" "3" "-type" "d"))
          unless (used-p path)
            collect (let ((path path))
                      (path-item path :busy '("-f" "qemu-system")
                                      :valid (lambda () (not (used-p path))))))))

(defun android-items ()
  (let ((sdk (home "Library/Android/sdk")))
    (append
     (emulator-items)
     (system-image-items sdk)
     (loop for kind in '("platforms" "sources" "build-tools" "ndk" "cmake")
           append (loop for path in (outdated (subdirectories (join sdk kind)) #'path-version)
                        unless (component-needed-p path)
                          collect (path-item path :busy *java-busy*))))))
