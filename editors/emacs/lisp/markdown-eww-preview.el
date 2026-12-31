;;; markdown-eww-preview.el --- Live Markdown preview in EWW  -*- lexical-binding: t; -*-

;; Copyright (C) 2026  Cormac Cannon

;; Author: Cormac Cannon
;; Keywords: text, tools
;; Version: 0.1.0
;; Package-Requires: ((emacs "31.1"))

;; This program is free software; you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.

;;; Commentary:

;; `markdown-eww-preview-mode' converts the buffer to HTML with Pandoc,
;; through `markdown-ts-convert', and renders it in EWW on each save.
;;
;; - The HTML is a temporary file beside the source, .mdprev-*.html, so
;;   that relative image links resolve.  It is deleted when the mode is
;;   turned off or the buffer is killed.
;; - `markdown-ts-convert' reads the live buffer.  The refresh runs on
;;   save only, to limit the number of Pandoc processes.
;; - EWW renders asynchronously, so a one-shot, buffer-local
;;   `eww-after-render-hook' restores the scroll position.  This assumes
;;   a single *eww* buffer: `eww-auto-rename-buffer' is nil, its default.

;;; Code:

(require 'eww)
(require 'markdown-ts-mode-x)

(defvar-local markdown-eww-preview-file nil
  "Temp HTML file backing the EWW preview of this buffer.")

(defun markdown-eww-preview--file ()
  "Return this buffer's preview HTML file, creating it beside the source."
  (or (and markdown-eww-preview-file
           (file-exists-p markdown-eww-preview-file)
           markdown-eww-preview-file)
      (setq markdown-eww-preview-file
            (make-temp-file (expand-file-name ".mdprev-" default-directory)
                            nil ".html"))))

(defun markdown-eww-preview--cleanup ()
  "Delete this buffer's preview HTML file."
  (when (and markdown-eww-preview-file
             (file-exists-p markdown-eww-preview-file))
    (delete-file markdown-eww-preview-file))
  (setq markdown-eww-preview-file nil))

(defun markdown-eww-preview-refresh ()
  "Convert the current buffer to HTML and (re)render it in EWW.
Focus stays in the source window; the preview's scroll position is
restored after EWW's asynchronous render."
  (when (derived-mode-p 'markdown-ts-mode)
    (let* ((html (markdown-eww-preview--file))
           (ewin (get-buffer-window "*eww*" 'visible))
           (start (and ewin (window-start ewin)))
           (pt    (and ewin (window-point ewin))))
      ;; nil input-file => current buffer contents (unsaved edits included).
      (markdown-ts-convert nil html '(html . pandoc) nil t t)
      (save-selected-window
        (select-window
         (or ewin
             (display-buffer (get-buffer-create "*eww*")
                             '(display-buffer-pop-up-window
                               (inhibit-same-window . t)))))
        (when start
          (with-current-buffer (get-buffer "*eww*")
            (letrec ((restore
                      (lambda ()
                        (remove-hook 'eww-after-render-hook restore t)
                        (when-let* ((w (get-buffer-window (current-buffer) 'visible)))
                          (set-window-start w start)
                          (set-window-point w pt)))))
              (add-hook 'eww-after-render-hook restore nil t))))
        (let ((inhibit-message t))
          (eww-open-file html))))))

;;;###autoload
(define-minor-mode markdown-eww-preview-mode
  "Live-preview the Markdown buffer in EWW, refreshing on save."
  :lighter " md-eww"
  (if markdown-eww-preview-mode
      (progn
        (add-hook 'after-save-hook #'markdown-eww-preview-refresh nil t)
        (add-hook 'kill-buffer-hook #'markdown-eww-preview--cleanup nil t)
        (markdown-eww-preview-refresh))
    (remove-hook 'after-save-hook #'markdown-eww-preview-refresh t)
    (remove-hook 'kill-buffer-hook #'markdown-eww-preview--cleanup t)
    (markdown-eww-preview--cleanup)))

(provide 'markdown-eww-preview)
;;; markdown-eww-preview.el ends here
