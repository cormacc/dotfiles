;;; clojure-pairs.el --- Move key-value pairs in Clojure maps and bindings  -*- lexical-binding: t; -*-

;; Copyright (C) 2026  Cormac Cannon

;; Author: Cormac Cannon
;; Keywords: languages
;; Version: 0.1.0
;; Package-Requires: ((emacs "31.1") (clojure-mode "5.1") (lispyville "0.1"))

;; This program is free software; you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.

;;; Commentary:

;; `clojure-pairs-drag-forward' and `clojure-pairs-drag-backward' move the
;; pair at point past its neighbour, in a map or in the binding vector of
;; a form in `clojure-align-binding-forms'.  Anywhere else, or with an
;; active region, they do what the lispyville command of the same name
;; does.
;;
;; A pair takes along the comments above it and the comment at the end of
;; its last line.  Point on a delimiter stands for the whole form.
;;
;; known-limit: a map or vector with a #_ form is refused, because the
;; discarded form makes the pairs ambiguous.  Remove the limit if that
;; becomes a nuisance.

;;; Code:

(require 'clojure-mode)
(require 'seq)

(declare-function lispyville-drag-forward "lispyville" (count))
(declare-function lispyville-drag-backward "lispyville" (count))

(defun clojure-pairs--container-p ()
  "Return non-nil if the form that opens at point holds pairs."
  (pcase (char-after)
    (?{ (not (eq (char-before) ?#)))    ; #{ is a set
    (?\[ (save-excursion
           (forward-comment (- (buffer-size)))
           (let ((end (point)))
             (skip-syntax-backward "w_")
             (let ((head (buffer-substring-no-properties (point) end)))
               (or (equal head ":let")
                   (and (eq (char-before) ?\()
                        (member head clojure-align-binding-forms)))))))))

(defun clojure-pairs--container ()
  "Return the position that opens the map or bindings around point, or nil."
  (save-excursion
    (let ((state (syntax-ppss)))
      (when (and (not (nth 8 state)) (looking-at-p "[])}]"))
        (setq state (syntax-ppss (nth 1 state))))
      (when-let* ((open (nth 1 state)))
        (goto-char open)
        (and (clojure-pairs--container-p) open)))))

(defun clojure-pairs--skip-blanks ()
  "Move past whitespace, commas and comments."
  (while (or (> (skip-chars-forward " \t\n,") 0)
             (forward-comment 1))))

(defun clojure-pairs--parse (open)
  "Return the pairs of the form at OPEN, as a list of (BEG END COMMENT).
COMMENT is non-nil when the pair ends with a comment."
  (save-excursion
    (let ((close (1- (scan-sexps open 1)))
          pairs)
      (goto-char (1+ open))
      (while (progn
               (skip-chars-forward " \t\n,")
               (let ((beg (point)))
                 (clojure-pairs--skip-blanks)
                 (when (< (point) close)
                   (dotimes (_ 2)
                     (clojure-pairs--skip-blanks)
                     (when (or (>= (point) close) (looking-at-p "#_"))
                       (user-error "The forms here do not make pairs"))
                     (clojure-forward-logical-sexp))
                   (skip-chars-backward ",")
                   (let ((end (point)))
                     (skip-chars-forward " \t,")
                     (if (eq (char-after) ?\;)
                         (progn (end-of-line)
                                (push (list beg (point) t) pairs))
                       (goto-char end)
                       (push (list beg end nil) pairs)))))))
      (nreverse pairs))))

(defun clojure-pairs--swap (first second)
  "Swap the adjacent pairs FIRST and SECOND, and indent them again.
Return markers for the new starts of SECOND and FIRST, in that order."
  (pcase-let* ((`(,beg1 ,end1 ,comment1) first)
               (`(,beg2 ,end2 ,comment2) second)
               (text1 (buffer-substring beg1 end1))
               (between (buffer-substring end1 beg2))
               (text2 (buffer-substring beg2 end2))
               (start2 (copy-marker beg1))
               (start1 nil))
    (goto-char beg1)
    (delete-region beg1 end2)
    (insert text2)
    ;; A comment must not swallow what follows it.
    (when (and comment2 (not (string-match-p "\\`[ \t,]*\n" between)))
      (insert "\n"))
    (insert between)
    (setq start1 (point-marker))
    (insert text1)
    (when (and comment1 (not (looking-at-p "[ \t]*$")))
      (insert "\n"))
    (let ((inhibit-message t))
      (indent-region start2 (line-end-position)))
    (list start2 start1)))

(defun clojure-pairs--drag (open count)
  "Move the pair at point, in the form at OPEN, COUNT places forward."
  (let ((step (if (< count 0) -1 1)))
    (atomic-change-group
      (dotimes (_ (abs count))
        (let* ((pairs (clojure-pairs--parse open))
               (index (or (seq-position pairs (point)
                                        (lambda (pair pos) (<= pos (nth 1 pair))))
                          (1- (length pairs))))
               (other (+ index step)))
          (unless (< -1 other (length pairs))
            (user-error "No pair to swap with"))
          (let* ((offset (max 0 (- (point) (car (nth index pairs)))))
                 (starts (clojure-pairs--swap (nth (min index other) pairs)
                                              (nth (max index other) pairs))))
            (goto-char (nth (if (> step 0) 1 0) starts))
            (forward-char offset)
            (mapc (lambda (marker) (set-marker marker nil)) starts)))))))

;;;###autoload
(defun clojure-pairs-drag-forward (count)
  "Move the pair at point COUNT places forward, or drag the form at point."
  (interactive "p")
  (if-let* (((not (use-region-p)))
            (open (clojure-pairs--container)))
      (clojure-pairs--drag open count)
    (lispyville-drag-forward count)))

;;;###autoload
(defun clojure-pairs-drag-backward (count)
  "Move the pair at point COUNT places backward, or drag the form at point."
  (interactive "p")
  (if-let* (((not (use-region-p)))
            (open (clojure-pairs--container)))
      (clojure-pairs--drag open (- count))
    (lispyville-drag-backward count)))

(provide 'clojure-pairs)
;;; clojure-pairs.el ends here
