;;; dep-source.el --- Browse the source of the dependency at point  -*- lexical-binding: t; -*-

;; Copyright (C) 2026  Cormac Cannon

;; Author: Cormac Cannon
;; Keywords: tools, vc
;; Version: 0.1.0
;; Package-Requires: ((emacs "29.1") (remoto "2.9"))

;; This program is free software; you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.

;;; Commentary:

;; `dep-source-browse' resolves the dependency at point to a GitHub or
;; Codeberg repository and opens it with `remoto-browse', at the tag or
;; commit that the project pins when the reference names one.  Nothing is
;; cloned.
;;
;; Recognised references:
;; - a forge URL, with an optional git+ prefix and ?ref= or ?rev= query,
;;   as Nix flake inputs write it;
;; - a Nix flake reference github:OWNER/REPO[/REF];
;; - an input node in flake.lock, at its locked revision;
;; - a deps.edn or bb.edn coordinate with :git/url, :git/tag, :git/sha;
;; - a deps.edn lib named io.github.OWNER/REPO or com.github.OWNER/REPO,
;;   which tools.deps resolves to that GitHub repository;
;; - a Maven coordinate (deps.edn :mvn/version, or a project.clj vector),
;;   through the <scm> element of its POM.  The POM comes from ~/.m2 when
;;   the dependency is downloaded, else from `dep-source-maven-repositories'.
;;
;; With nothing recognised, `remoto-browse' prompts as usual.

;;; Code:

(require 'cl-lib)
(require 'subr-x)
(require 'url)

(declare-function remoto-browse "remoto" (input))

(defgroup dep-source nil
  "Browse the source of the dependency at point."
  :group 'tools)

(defcustom dep-source-maven-repositories
  '("https://repo1.maven.org/maven2/" "https://repo.clojars.org/")
  "Maven repositories to ask for a POM that is not in ~/.m2, in order."
  :type '(repeat string))

(defcustom dep-source-local-maven-repository "~/.m2/repository/"
  "Local Maven repository, read before the network."
  :type 'directory)

(defconst dep-source--forges
  '(("github.com" . "/gh:") ("codeberg.org" . "/cb:"))
  "Hosts that remoto browses, with the path prefix for each.")

(defun dep-source--input (prefix owner repo &optional ref)
  "Return the `remoto-browse' input for OWNER/REPO at REF under PREFIX."
  (concat prefix owner "/" (string-remove-suffix ".git" repo)
          (and ref (not (string-empty-p ref)) (not (equal ref "HEAD"))
               (concat "@" ref))))

(defun dep-source--from-url (url &optional ref)
  "Return the `remoto-browse' input for the repository URL at REF.
Return nil when URL names no host in `dep-source--forges'.  A ref=, rev=
or tag= query in URL takes the place of REF."
  (let ((url (string-remove-prefix "git+" url)))
    (when (string-match (rx bos (or "https://" "http://" "ssh://git@" "git://" "git@")
                            (group (+ (not (any "/:"))))
                            (any "/:")
                            (group (+ (not (any "/"))))
                            "/"
                            (group (+ (not (any "/?#"))))
                            (? (group (any "/?#") (* anything)))
                            eos)
                        url)
      (let ((host (match-string 1 url))
            (owner (match-string 2 url))
            (repo (match-string 3 url))
            (rest (match-string 4 url)))
        (when-let* ((prefix (cdr (assoc host dep-source--forges))))
          (if (and rest (string-prefix-p "/" rest) (> (length rest) 1))
              ;; A deeper page (tree, blob, pull) names more than the
              ;; repository; remoto parses those URLs itself.
              url
            (when (and rest (string-match (rx (or "?" "&") (or "ref" "rev" "tag") "="
                                              (group (+ (not (any "&#")))))
                                          rest))
              (setq ref (match-string 1 rest)))
            (dep-source--input prefix owner repo ref)))))))

(defun dep-source--token-at-point ()
  "Return the whitespace- or quote-delimited token at point, or nil."
  (save-excursion
    (let* ((stop " \t\n\"'`()[]{},;<>")
           (beg (progn (skip-chars-backward (concat "^" stop)) (point)))
           (end (progn (skip-chars-forward (concat "^" stop)) (point))))
      (when (< beg end)
        (buffer-substring-no-properties beg end)))))

(defun dep-source--from-token (token)
  "Return the `remoto-browse' input for TOKEN, a URL or flake reference."
  (cond
   ((string-match (rx bos "github:" (group (+ (not (any "/"))))
                      "/" (group (+ (not (any "/?"))))
                      (? "/" (group (+ (not (any "?")))))
                      (? (group "?" (* anything)))
                      eos)
                  token)
    (let ((owner (match-string 1 token))
          (repo (match-string 2 token))
          (ref (match-string 3 token))
          (query (match-string 4 token)))
      (when (and query (string-match (rx (or "ref" "rev") "=" (group (+ (not (any "&")))))
                                     query))
        (setq ref (match-string 1 query)))
      (dep-source--input "/gh:" owner repo ref)))
   ((string-match-p (rx bos (? "git+") (or "http" "ssh://" "git://" "git@")) token)
    (dep-source--from-url token))))

(defun dep-source--flake-node-name ()
  "Return the name of the flake.lock node at point, or nil.
Point can be anywhere in the node, or on the line that starts it."
  (save-excursion
    ;; On the name itself, move into the object that it introduces.
    (when (= 2 (length (nth 9 (syntax-ppss))))
      (goto-char (line-end-position)))
    ;; The enclosing objects, outermost first: root, "nodes", the node.
    (pcase (nth 9 (syntax-ppss))
      (`(,_ ,nodes ,node . ,_)
       (cl-flet ((key (position)
                   (goto-char position)
                   (and (looking-back "\"\\([^\"]+\\)\"[ \t]*:[ \t]*"
                                      (line-beginning-position))
                        (match-string-no-properties 1))))
         (and (equal (key nodes) "nodes") (key node)))))))

(defun dep-source--from-flake-lock ()
  "Return the `remoto-browse' input for the flake.lock node at point."
  (when-let* (((equal (file-name-nondirectory (or buffer-file-name "")) "flake.lock"))
              (name (dep-source--flake-node-name))
              (lock (save-excursion
                      (goto-char (point-min))
                      (json-parse-buffer :object-type 'alist)))
              (locked (let-alist lock
                        (alist-get 'locked (alist-get (intern name) .nodes)))))
    (let-alist locked
      (or (if (equal .type "github")
              (and (member .host '(nil "github.com"))
                   (dep-source--input "/gh:" .owner .repo .rev))
            (and .url (dep-source--from-url .url .rev)))
          (user-error "No remoto forge for flake input %s" name)))))

;;;; Clojure

(defun dep-source--lib-p (string)
  "Non-nil if STRING reads as a Clojure lib symbol."
  (and string (string-match-p (rx bos (any alpha "_") (* (not (any space ":"))) eos) string)))

(defun dep-source--clojure-entry ()
  "Return (LIB . COORD) for the Clojure dependency at point, or nil.
LIB is the lib symbol name.  COORD is the text of the coordinate map
in deps.edn, or of the version string in a project.clj vector."
  (save-excursion
    (let* ((string-start (nth 8 (syntax-ppss)))
           (at (unless string-start (thing-at-point 'symbol t))))
      (unless (dep-source--lib-p at)
        ;; Point is in the coordinate: in deps.edn the lib precedes the
        ;; map, in project.clj it starts the vector.
        (when string-start (goto-char string-start))
        (ignore-errors
          (backward-up-list 1 t t)
          (if (eq (char-after) ?\[)
              (progn (forward-char) (forward-comment (buffer-size)))
            (backward-sexp))
          (setq at (thing-at-point 'symbol t))))
      (when (dep-source--lib-p at)
        (goto-char (cdr (bounds-of-thing-at-point 'symbol)))
        (forward-comment (buffer-size))
        (let ((beg (point)))
          (when (and (memq (char-after) '(?\{ ?\"))
                     (ignore-errors (forward-sexp) t))
            (cons at (buffer-substring-no-properties beg (point)))))))))

(defun dep-source--edn-string (key coord)
  "Return the string value of KEY in COORD, an EDN map as text."
  (when (string-match (concat (regexp-quote key) "[ \t\n,]+\"\\([^\"]+\\)\"") coord)
    (match-string 1 coord)))

(defun dep-source--maven-coordinate (lib)
  "Return (GROUP . ARTIFACT) for the Clojure LIB symbol name."
  (let* ((lib (replace-regexp-in-string (rx "$" (* anything) eos) "" lib))
         (parts (split-string lib "/")))
    (if (cdr parts)
        (cons (car parts) (cadr parts))
      (cons lib lib))))

(defun dep-source--fetch (url)
  "Return the body of URL, or nil unless the server answers 200."
  (when-let* ((buffer (ignore-errors (url-retrieve-synchronously url t t 15))))
    (with-current-buffer buffer
      (unwind-protect
          (when (and (boundp 'url-http-response-status)
                     (eql url-http-response-status 200))
            (goto-char (point-min))
            (when (re-search-forward "\r?\n\r?\n" nil t)
              (decode-coding-string
               (buffer-substring-no-properties (point) (point-max)) 'utf-8)))
        (kill-buffer buffer)))))

(defun dep-source--pom (group artifact version)
  "Return the POM text of GROUP/ARTIFACT at VERSION, or nil."
  (let* ((path (format "%s/%s/%s/%s-%s.pom" (subst-char-in-string ?. ?/ group)
                       artifact version artifact version))
         (local (expand-file-name path dep-source-local-maven-repository)))
    (if (file-readable-p local)
        (with-temp-buffer
          (insert-file-contents local)
          (buffer-string))
      (cl-some (lambda (repository) (dep-source--fetch (concat repository path)))
               dep-source-maven-repositories))))

(defun dep-source--pom-scm (pom)
  "Return (URL . TAG) from the <scm> element of POM, or nil."
  (when (string-match (rx "<scm>" (group (*? anything)) "</scm>") pom)
    (let ((scm (match-string 1 pom)))
      (cl-flet ((field (name)
                  (and (string-match (format "<%s>\\s-*\\([^<]+?\\)\\s-*</%s>" name name) scm)
                       (match-string 1 scm))))
        (when-let* ((url (or (field "url")
                             (when-let* ((connection (field "connection")))
                               (string-remove-prefix "scm:git:" connection)))))
          (cons url (field "tag")))))))

(defun dep-source--from-clojure ()
  "Return the `remoto-browse' input for the Clojure dependency at point."
  (when-let* ((entry (dep-source--clojure-entry)))
    (let* ((lib (car entry))
           (coord (cdr entry))
           (ref (or (dep-source--edn-string ":git/tag" coord)
                    (dep-source--edn-string ":git/sha" coord)))
           (git-url (dep-source--edn-string ":git/url" coord)))
      (cond
       ((dep-source--edn-string ":local/root" coord)
        (user-error "%s is a local dependency" lib))
       (git-url (or (dep-source--from-url git-url ref)
                    (user-error "No remoto forge for %s" git-url)))
       ;; With a Maven version, the name is only a Maven group.
       ((and (string-prefix-p "{" coord)
             (not (dep-source--edn-string ":mvn/version" coord))
             (string-match (rx bos (or "io" "com") ".github." (group (+ (not (any "/"))))
                               "/" (group (+ anything)) eos)
                           lib))
        (dep-source--input "/gh:" (match-string 1 lib) (match-string 2 lib) ref))
       (t
        (let ((version (or (dep-source--edn-string ":mvn/version" coord)
                           (and (string-prefix-p "\"" coord) (read coord))))
              (maven (dep-source--maven-coordinate lib)))
          (unless version
            (user-error "No version for %s: cannot find its POM" lib))
          (let* ((pom (or (dep-source--pom (car maven) (cdr maven) version)
                          (user-error "No POM for %s %s" lib version)))
                 (scm (or (dep-source--pom-scm pom)
                          (user-error "The POM of %s %s names no SCM" lib version))))
            (or (dep-source--from-url (car scm) (cdr scm))
                (user-error "No remoto forge for %s" (car scm))))))))))

;;;###autoload
(defun dep-source-browse ()
  "Browse the source repository of the dependency at point with remoto.
Prompt with `remoto-browse' when point names no dependency."
  (interactive)
  ;; Clojure goes first: a :git/url token alone would lose the pinned tag.
  (let ((input (or (dep-source--from-flake-lock)
                   (when (derived-mode-p 'clojure-mode)
                     (dep-source--from-clojure))
                   (when-let* ((token (dep-source--token-at-point)))
                     (dep-source--from-token token)))))
    (if input
        (progn (message "Browsing %s" input)
               (remoto-browse input))
      (call-interactively #'remoto-browse))))

(provide 'dep-source)
;;; dep-source.el ends here
