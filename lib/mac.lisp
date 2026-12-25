;;;; What piles up on any Mac: application caches, the Trash, installers, backups.

(in-package :cleaner)

(defparameter *smallest-cache* (* 10 1024 1024))
(defparameter *old-installer-days* 30)

(defun children (path)
  "Everything directly in directory PATH; says so when macOS denies access."
  (when (eq (file-kind path) :directory)
    (multiple-value-bind (lines code)
        (run "find" (list path "-mindepth" "1" "-maxdepth" "1" "-not" "-name" ".DS_Store"))
      (unless (zerop code) (say :no-access (tidy path)))
      lines)))

(defparameter *browser-caches*
  '("Google/Chrome" "Google/Chrome Beta" "Chromium" "BraveSoftware/Brave-Browser" "Firefox"
    "Microsoft Edge" "Arc" "company.thebrowser.Browser" "com.operasoftware.Opera" "Vivaldi"
    "Yandex/YandexBrowser")
  "Under Library/Caches. History, passwords and cookies are stored elsewhere.")

(defun browser-items ()
  (loop for name in *browser-caches*
        for path = (home (join "Library/Caches" name))
        when (eq (file-kind path) :directory)
          collect (path-item path :busy :open-files)))

(defun paths-except (paths known)
  "PATHS without KNOWN ones; a directory with a known one inside gives its other children."
  (loop for path in paths
        append (cond ((member path known :test #'string=) '())
                     ((some (lambda (other) (inside-any-p other (list path))) known)
                      (paths-except (children path) known))
                     (t (list path)))))

(defun application-items ()
  "Caches and logs of applications, except Apple's and those in other categories."
  (let ((known (append (loop for (relative) in *caches* collect (home relative))
                       (loop for name in *browser-caches*
                             collect (home (join "Library/Caches" name))))))
    (remove-if
     (lambda (item) (< (item-size item) *smallest-cache*))
     (parallel-map
      (lambda (path)
        (let ((item (path-item path :busy :open-files)))
          (setf (item-size item) (disk-size path))
          item))
      (remove-if (lambda (path) (starts-with-p "com.apple." (base-name path)))
                 (paths-except (append (children (home "Library/Caches"))
                                       (children (home "Library/Logs")))
                               known))))))

(defun trash-items () (mapcar #'path-item (children (home ".Trash"))))

(defun personal-items ()
  (append
   (loop for path in (run "find" (list (home "Downloads") "-maxdepth" "1" "-type" "f"
                                       "(" "-iname" "*.dmg" "-o" "-iname" "*.pkg"
                                       "-o" "-iname" "*.iso" "-o" "-iname" "*.xip" ")"))
         when (>= (age-in-days path) (or *days* *old-installer-days*))
           collect (path-item path))
   (mapcar #'path-item
           (run "find" (list (home "Library/iTunes") "-type" "f" "-name" "*.ipsw")))
   (loop for path in (children (home "Library/Application Support/MobileSync/Backup"))
         when (eq (file-kind path) :directory)
           collect (path-item path :label (msg :backup (base-name path))))))
