;;; xref-fallback.el --- Ask each Xref backend in turn  -*- lexical-binding: t; -*-

;; Copyright (C) 2026  Cormac Cannon

;; Author: Cormac Cannon
;; Keywords: tools
;; Version: 0.1.0
;; Package-Requires: ((emacs "31.1"))

;; This program is free software; you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.

;;; Commentary:

;; Xref uses the first backend that applies to a buffer, and does not ask
;; the others when that one finds nothing.  `xref-fallback-backend' stands
;; in front of them, and asks each in the same order until one answers.
;; Turn it on per buffer with `xref-fallback-setup'.
;;
;; Each backend gets its own identifier at point, because Eglot goes by
;; the position in the buffer and not by a name.  For the same reason an
;; identifier that the user typed goes to the first backend only: Eglot
;; would answer for the symbol at point.
;;
;; The tags backend is left out, because it asks for a tags file.

;;; Code:

(require 'cl-lib)
(require 'seq)
(require 'xref)

(defun xref-fallback-backend ()
  "Return a backend that asks the other backends of this buffer in turn.
Return nil when fewer than two apply, so that Xref works as usual."
  (let (backends)
    (run-hook-wrapped 'xref-backend-functions
                      (lambda (function)
                        (unless (eq function #'xref-fallback-backend)
                          (when-let* ((backend (funcall function))
                                      ((not (eq backend 'etags))))
                            (cl-pushnew backend backends)))
                        nil))
    (when (cdr backends)
      (cons 'xref-fallback (nreverse backends)))))

(defun xref-fallback--first (backends identifier query)
  "Return the first result of QUERY for IDENTIFIER from BACKENDS.
QUERY takes a backend and an identifier.  An error counts as no result,
except from the last backend."
  (if (not (equal identifier (xref-backend-identifier-at-point (car backends))))
      (funcall query (car backends) identifier)
    (seq-some
     (lambda (backend)
       (let ((result
              (condition-case err
                  (funcall query backend (xref-backend-identifier-at-point backend))
                (error (when (eq backend (car (last backends)))
                         (signal (car err) (cdr err)))))))
         ;; An answer from a later backend can mean that the REPL is stale.
         (when (and result (not (eq backend (car backends))))
           (message "%s found nothing; the answer is from %s" (car backends) backend))
         result))
     backends)))

(cl-defmethod xref-backend-identifier-at-point ((backend (head xref-fallback)))
  (xref-backend-identifier-at-point (cadr backend)))

(cl-defmethod xref-backend-definitions ((backend (head xref-fallback)) identifier)
  (xref-fallback--first (cdr backend) identifier #'xref-backend-definitions))

(cl-defmethod xref-backend-references ((backend (head xref-fallback)) identifier)
  (xref-fallback--first (cdr backend) identifier #'xref-backend-references))

(cl-defmethod xref-backend-apropos ((backend (head xref-fallback)) pattern)
  (xref-backend-apropos (cadr backend) pattern))

(cl-defmethod xref-backend-identifier-completion-table
  ((backend (head xref-fallback)))
  (xref-backend-identifier-completion-table (cadr backend)))

;;;###autoload
(defun xref-fallback-setup ()
  "Put `xref-fallback-backend' in front of the backends of this buffer."
  ;; CIDER adds its backend at depth -90.
  (add-hook 'xref-backend-functions #'xref-fallback-backend -95 t))

(provide 'xref-fallback)
;;; xref-fallback.el ends here
