;;;; Containers and images of podman and docker. Volumes are never touched.

(in-package :cleaner)

(defun parse-size (text)
  "Bytes from decimal notation, such as \"69.1 MB\" or \"69.1MB\"."
  (let* ((unit-start (position-if #'alpha-char-p text))
         (number (string-right-trim " " (subseq text 0 unit-start)))
         (unit (subseq text unit-start)))
    (let* ((parts (split #\. number))
           (fraction (or (second parts) "")))
      (round (* (+ (parse-integer (first parts))
                   (if (string= fraction "")
                       0
                       (/ (parse-integer fraction) (expt 10 (length fraction)))))
                (ecase (char-upcase (char unit 0))
                  (#\B 1) (#\K 1000) (#\M 1000000) (#\G 1000000000)
                  (#\T 1000000000000)))))))

(defparameter *default-container-days* 14)

(defun container-days () (or *days* *default-container-days*))

(defun engine-lines (engine &rest args)
  "Output lines of ENGINE, or nothing with a message when it does not respond."
  (multiple-value-bind (lines code) (run engine args :merge-errors t)
    (cond ((zerop code) (remove "" lines :test #'string=))
          (t (say :engine-down engine (first lines)) '()))))

(defun container-item (engine id name image)
  (make-item :label (msg :container engine name image)
             :command (list engine "rm" id)))

(defun image-item (engine id size name)
  (let ((reference (if (search "<none>" name) id name)))
    (make-item :label (msg :image engine reference)
               :size (parse-size size)
               :command (list engine "rmi" reference))))

(defun podman-items ()
  (let ((until (format nil "until=~dh" (* 24 (container-days))))
        (image-format "{{.ID}}|{{.Size}}|{{.Repository}}:{{.Tag}}"))
    (append
     (loop for line in (engine-lines "podman" "ps" "-a" "--filter" "status=exited"
                                     "--filter" "status=created" "--filter" until
                                     "--format" "{{.ID}}|{{.Names}}|{{.Image}}")
           collect (apply #'container-item "podman" (split #\| line)))
     ;; Old unused images, plus untagged leftovers of rebuilds of any age.
     (loop for line in (remove-duplicates
                        (loop for filter in (list until "dangling=true")
                              append (engine-lines "podman" "images" "--filter" filter
                                                   "--filter" "containers=false"
                                                   "--format" image-format))
                        :test #'string=)
           collect (apply #'image-item "podman" (split #\| line))))))

(defun old-date-p (text) (>= (days-since text) (container-days)))

(defun docker-items ()
  ;; Docker cannot filter containers by age or images by use, so do it here.
  (let* ((containers (engine-lines "docker" "ps" "-a" "--no-trunc"
                                   "--format" "{{.ID}}|{{.Names}}|{{.Image}}|{{.State}}|{{.CreatedAt}}"))
         (used (when containers
                 (apply #'engine-lines "docker" "inspect" "--type" "container"
                        "--format" "{{.Image}}"
                        (mapcar (lambda (line) (first (split #\| line))) containers)))))
    (append
     (loop for line in containers
           for (id name image state created) = (split #\| line)
           when (and (member state '("exited" "created" "dead") :test #'string=)
                     (old-date-p created))
             collect (container-item "docker" id name image))
     (loop for line in (engine-lines "docker" "image" "ls" "--no-trunc" "--format"
                                     "{{.ID}}|{{.Size}}|{{.Repository}}:{{.Tag}}|{{.CreatedAt}}")
           for (id size name created) = (split #\| line)
           when (and (not (member id used :test #'string=))
                     (or (search "<none>" name) (old-date-p created)))
             collect (image-item "docker" id size name))
     (loop for line in (engine-lines "docker" "system" "df" "--format"
                                     "{{.Type}}|{{.Reclaimable}}")
           for (type size) = (split #\| line)
           when (and (string= type "Build Cache") (plusp (parse-size size)))
             collect (make-item :label (msg :build-cache "docker")
                                :size (parse-size size)
                                :command `("docker" "builder" "prune" "--all" "--force"
                                           ,@(when *days*
                                               (list "--filter"
                                                     (format nil "until=~dh"
                                                             (* 24 *days*))))))))))

(defun docker-installed-p ()
  "True for the real docker, not for podman under its name."
  (and (installed-p "docker")
       (notany (lambda (line) (search "podman" line :test #'char-equal))
               (run "docker" '("--version") :merge-errors t))))

(defun container-items ()
  (append (when (installed-p "podman") (podman-items))
          (when (docker-installed-p) (docker-items))))
