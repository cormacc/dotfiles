;;; nexus-eldoc.el --- Nexus action signatures in ElDoc  -*- lexical-binding: t; -*-

;; Copyright (C) 2026  Cormac Cannon

;; Author: Cormac Cannon
;; Keywords: languages, tools
;; Version: 0.1.0
;; Package-Requires: ((emacs "31.1") (clojure-mode "5.0"))

;; This program is free software; you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.

;;; Commentary:

;; With point on the keyword of an action vector, such as
;; [:actions/delay 10], ElDoc shows the arguments that its Nexus
;; registration takes: [:actions/delay ms actions].  The arguments that
;; Nexus supplies are hidden: two for an effect, one for an action or a
;; placeholder.  A handler that is not an inline `fn' shows by name.
;;
;; The lookup is a ripgrep search of the project for the keyword as
;; written.  Thus ::save matches any file that registers the same text,
;; and an aliased keyword is not resolved.

;;; Code:

(require 'clojure-mode)
(require 'project)
(require 'subr-x)

(defun nexus-eldoc--registration (keyword root)
  "Return (KIND . HANDLER) for the Nexus registration of KEYWORD below ROOT.
HANDLER is the argument vector of an inline fn, else the handler's source text."
  ;; envrc sets these per buffer, and a temporary buffer does not inherit them.
  (let ((path exec-path)
        (environment process-environment))
    (with-temp-buffer
      (setq-local exec-path path
                  process-environment environment)
      (when (eql 0 (process-file
                    "rg" nil '(t nil) nil "--multiline" "--no-heading" "--with-filename"
                    "--line-number" "--max-count=1" "--glob=*.clj*" "-e"
                    (format "register-(effect|action|placeholder)!\\s+%s[\\s)]"
                            (regexp-quote keyword))
                    (expand-file-name root)))
        (goto-char (point-min))
        (when (looking-at "\\(.+?\\):\\([0-9]+\\):.*register-\\([a-z]+\\)!")
          (let ((file (match-string 1))
                (line (string-to-number (match-string 2)))
                (kind (match-string 3)))
            (erase-buffer)
            (insert-file-contents file)
            (set-syntax-table clojure-mode-syntax-table)
            (setq-local parse-sexp-ignore-comments t)
            (forward-line (1- line))
            (search-forward keyword)
            (forward-comment (point-max))
            (while (eq (char-after) ?^)     ; metadata such as ^:nexus/batch
              (forward-char)
              (forward-sexp)
              (forward-comment (point-max)))
            (when (looking-at "(fn\\_>")
              (search-forward "["))
            (when (eq (char-before) ?\[) (backward-char))
            (cons kind (buffer-substring-no-properties
                        (point) (progn (forward-sexp) (point))))))))))

(defun nexus-eldoc--signature (keyword kind handler)
  "Format KEYWORD and HANDLER as an action vector, without implicit arguments."
  (if (not (string-prefix-p "[" handler))
      (format "%s -> %s" keyword handler)
    (let ((args (with-temp-buffer
                  (insert (substring handler 1 -1))
                  (set-syntax-table clojure-mode-syntax-table)
                  (goto-char (point-min))
                  (ignore-errors (forward-sexp (if (equal kind "effect") 2 1)))
                  (string-trim (buffer-substring (point) (point-max))))))
      (format "[%s]" (string-trim (concat keyword " " args))))))

(defun nexus-eldoc (callback &rest _)
  "Report the arguments of the Nexus action at point to CALLBACK."
  (when-let* ((keyword (thing-at-point 'symbol t))
              ((string-match-p "\\`::?[^:]+\\'" keyword))
              ((nth 1 (syntax-ppss)))
              ((eq (char-after (nth 1 (syntax-ppss))) ?\[))
              (project (project-current))
              (found (nexus-eldoc--registration keyword (project-root project))))
    (funcall callback (nexus-eldoc--signature keyword (car found) (cdr found))
             :thing keyword :face 'font-lock-keyword-face)
    t))

;;;###autoload
(defun nexus-eldoc-setup ()
  "Add Nexus signatures to eldoc in this buffer."
  (add-hook 'eldoc-documentation-functions #'nexus-eldoc nil t))

(provide 'nexus-eldoc)
;;; nexus-eldoc.el ends here
