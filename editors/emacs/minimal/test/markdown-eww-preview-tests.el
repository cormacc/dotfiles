;;; markdown-eww-preview-tests.el --- Tests for markdown-eww-preview  -*- lexical-binding: t; -*-

;; Conversion and rendering are stubbed: the real ones need Pandoc, a
;; Markdown grammar and an asynchronous EWW render.

;;; Code:

(require 'cl-lib)
(require 'ert)
(require 'markdown-eww-preview)

(defmacro markdown-eww-preview-tests--with-source (&rest body)
  "Run BODY in a Markdown source buffer in a new directory, `dir'.
`converted' lists the output files, the latest first."
  (declare (indent 0))
  `(let ((dir (file-name-as-directory (make-temp-file "mdprev" t)))
         converted)
     (unwind-protect
         (cl-letf (((symbol-function 'markdown-ts-convert)
                    (lambda (_input output &rest _) (push output converted)))
                   ((symbol-function 'eww-open-file) #'ignore))
           (with-current-buffer (generate-new-buffer "source.md")
             (setq default-directory dir
                   major-mode 'markdown-ts-mode)
             (unwind-protect (progn ,@body)
               (when (buffer-live-p (current-buffer)) (kill-buffer)))))
       (delete-directory dir t))))

(defun markdown-eww-preview-tests--files (dir)
  "Return the preview files in DIR."
  (directory-files dir nil "\\`\\.mdprev-.*\\.html\\'"))

(ert-deftest markdown-eww-preview-reuses-one-file-beside-the-source ()
  (markdown-eww-preview-tests--with-source
    (markdown-eww-preview-mode 1)
    (run-hooks 'after-save-hook)
    (should (= 2 (length converted)))
    (should (equal (car converted) (cadr converted)))
    (should (= 1 (length (markdown-eww-preview-tests--files dir))))))

(ert-deftest markdown-eww-preview-cleans-up-when-turned-off ()
  (markdown-eww-preview-tests--with-source
    (markdown-eww-preview-mode 1)
    (markdown-eww-preview-mode -1)
    (should-not (markdown-eww-preview-tests--files dir))
    (run-hooks 'after-save-hook)
    (should (= 1 (length converted)))))

(ert-deftest markdown-eww-preview-cleans-up-when-the-buffer-is-killed ()
  (markdown-eww-preview-tests--with-source
    (markdown-eww-preview-mode 1)
    (should (markdown-eww-preview-tests--files dir))
    (let ((source (current-buffer)))
      (with-temp-buffer
        (kill-buffer source)
        (should-not (markdown-eww-preview-tests--files dir))))))

(provide 'markdown-eww-preview-tests)
;;; markdown-eww-preview-tests.el ends here
