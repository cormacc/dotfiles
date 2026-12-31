;;; xref-fallback-tests.el --- Tests for xref-fallback  -*- lexical-binding: t; -*-

;;; Code:

(require 'ert)
(require 'xref-fallback)

(defvar xref-fallback-tests--answers nil
  "Alist of backend to its answer: a list, or an error symbol to signal.")
(defvar xref-fallback-tests--asked nil
  "Backends asked, with the identifier that each got, the latest first.")

(defun xref-fallback-tests--answer (backend identifier)
  "Record that BACKEND was asked for IDENTIFIER, and answer."
  (push (cons backend identifier) xref-fallback-tests--asked)
  (let ((answer (alist-get backend xref-fallback-tests--answers)))
    (if (and answer (symbolp answer)) (signal answer '("failed")) answer)))

(cl-defmethod xref-backend-identifier-at-point ((_ (eql fake-repl))) "name")
(cl-defmethod xref-backend-identifier-at-point ((_ (eql fake-lsp))) "at point")
(cl-defmethod xref-backend-definitions ((_ (eql fake-repl)) id)
  (xref-fallback-tests--answer 'fake-repl id))
(cl-defmethod xref-backend-definitions ((_ (eql fake-lsp)) id)
  (xref-fallback-tests--answer 'fake-lsp id))

(defun xref-fallback-tests--definitions (answers &optional identifier)
  "Return the definitions of IDENTIFIER, or of point, given ANSWERS."
  (with-temp-buffer
    (setq xref-fallback-tests--answers answers
          xref-fallback-tests--asked nil)
    (add-hook 'xref-backend-functions (lambda () 'fake-lsp) nil t)
    (add-hook 'xref-backend-functions (lambda () 'fake-repl) -90 t)
    (xref-fallback-setup)
    (let ((backend (xref-find-backend))
          (inhibit-message t))
      (should (equal backend '(xref-fallback fake-repl fake-lsp)))
      (xref-backend-definitions
       backend (or identifier (xref-backend-identifier-at-point backend))))))

(ert-deftest xref-fallback-stops-at-the-first-answer ()
  (should (equal (xref-fallback-tests--definitions '((fake-repl 1) (fake-lsp 2))) '(1)))
  (should (equal xref-fallback-tests--asked '((fake-repl . "name")))))

(ert-deftest xref-fallback-asks-the-next-with-its-own-identifier ()
  (should (equal (xref-fallback-tests--definitions '((fake-repl) (fake-lsp 2))) '(2)))
  (should (equal (car xref-fallback-tests--asked) '(fake-lsp . "at point"))))

(ert-deftest xref-fallback-passes-over-an-error ()
  (should (equal (xref-fallback-tests--definitions '((fake-repl . error) (fake-lsp 2)))
                 '(2)))
  (should-error (xref-fallback-tests--definitions '((fake-repl) (fake-lsp . error)))))

(ert-deftest xref-fallback-asks-only-the-first-for-a-typed-identifier ()
  (should-not (xref-fallback-tests--definitions '((fake-repl) (fake-lsp 2)) "other"))
  (should (equal xref-fallback-tests--asked '((fake-repl . "other")))))

(ert-deftest xref-fallback-steps-aside-for-a-single-backend ()
  (with-temp-buffer
    (add-hook 'xref-backend-functions (lambda () 'fake-lsp) nil t)
    (xref-fallback-setup)
    (should (eq (xref-find-backend) 'fake-lsp))))

(provide 'xref-fallback-tests)
;;; xref-fallback-tests.el ends here
