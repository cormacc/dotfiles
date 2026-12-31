;;; clojure-sibling.el --- Switch between Clojure source, test and scene files  -*- lexical-binding: t; -*-

;; Copyright (C) 2026  Cormac Cannon

;; Author: Cormac Cannon
;; Keywords: languages, convenience
;; Version: 0.1.0
;; Package-Requires: ((emacs "31.1"))

;; This program is free software; you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.

;;; Commentary:

;; `clojure-sibling-toggle-test' switches between a source file and its
;; test, and `clojure-sibling-toggle-scene' between a component and its
;; Portfolio scene.  Several existing siblings give a choice; none gives
;; an offer to create the first candidate.
;;
;; The rules match the path relative to the project root.  The built-in
;; `find-sibling-file' matches the absolute path, so a checkout below a
;; directory named src can match in the wrong place.

;;; Code:

(require 'project)
(require 'seq)

(defvar clojure-sibling-test-rules
  '(("/src/\\(.+\\)\\.clj[cs]?\\'"
     "/test/\\1_test.clj" "/test/\\1_test.cljc" "/test/\\1_test.cljs")
    ("/test/\\(.+\\)_test\\.clj[cs]?\\'"
     "/src/\\1.clj" "/src/\\1.cljc" "/src/\\1.cljs"))
  "Source and test pairs, in `find-sibling-rules' form.")

(defvar clojure-sibling-scene-rules
  '(("/portfolio/\\(?:src/\\)?\\(.+\\)_scenes\\.clj[cs]\\'"
     "/src/\\1.cljc" "/src/\\1.cljs")
    ("/src/\\(.+\\)\\.clj[cs]\\'"
     "/portfolio/\\1_scenes.cljs" "/portfolio/\\1_scenes.cljc"
     "/portfolio/src/\\1_scenes.cljs" "/portfolio/src/\\1_scenes.cljc"))
  "Component and Portfolio scene pairs, in `find-sibling-rules' form.")

(defun clojure-sibling--find (rules)
  "Visit the sibling of this file under RULES, matched below the project root."
  (let* ((root (expand-file-name (project-root (project-current t))))
         (file (concat "/" (file-relative-name buffer-file-name root)))
         (candidates
          (seq-mapcat
           (pcase-lambda (`(,match . ,expansions))
             (when (string-match match file)
               (mapcar (lambda (e)
                         (concat (directory-file-name root)
                                 (replace-match e t nil file)))
                       expansions)))
           rules))
         (found (seq-filter #'file-exists-p candidates)))
    (cond ((cdr found) (find-file (completing-read "Sibling: " found nil t)))
          (found (find-file (car found)))
          (candidates (find-file (read-file-name "Create sibling: " nil nil nil
                                                 (car candidates))))
          (t (user-error "No sibling rule matches %s" file)))))

;;;###autoload
(defun clojure-sibling-toggle-test ()
  "Switch between a source file and its test."
  (interactive)
  (clojure-sibling--find clojure-sibling-test-rules))

;;;###autoload
(defun clojure-sibling-toggle-scene ()
  "Switch between a component and its Portfolio scene."
  (interactive)
  (clojure-sibling--find clojure-sibling-scene-rules))

(provide 'clojure-sibling)
;;; clojure-sibling.el ends here
