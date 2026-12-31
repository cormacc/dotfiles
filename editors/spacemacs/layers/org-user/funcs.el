;;; packages.el --- org-user layer packages file for Spacemacs.
;;
;; Copyright (c) 2012-2018 Sylvain Benner & Contributors
;;
;; Author: Cormac Cannon <cormacc@nmdburger>
;; URL: https://github.com/syl20bnr/spacemacs
;;
;; This file is not part of GNU Emacs.
;;
;;; License: GPLv3

(defun org-user/configure-babel ()
  (setq org-confirm-babel-evaluate nil)
  (require 'ob-ruby)
  ;; Configure clojure backend to use babashka -- otherwise need leiningen and a running repl to eval codeblocks
  (require 'ob-clojure)
  (setq org-babel-clojure-backend 'babashka)
  ;; TODO Remind myself why this is necessary.... and why not necessary for clojure...
  (org-babel-do-load-languages
   'org-babel-load-languages
   '((C . t)
     (emacs-lisp . t)
     (http . t)
     (js . t)
     (plantuml . t)
     (python . t)
     (ruby . t)
     (shell . t)
     (typescript . t))))

(defun org-user/configure-exports ()
  (setq org-export-with-sub-superscripts "{}")
  ;; Output to docx rather than odf
  (setq org-odt-preferred-output-format "docx")
  ;; TODO: Figure out why I needed this?
  (defun toggle-org-html-export-on-save ()
    (interactive)
    (if (memq 'org-html-export-to-html after-save-hook)
        (progn
          (remove-hook 'after-save-hook 'org-html-export-to-html t)
          (message "Disabled org html export on save for current buffer..."))
      (add-hook 'after-save-hook 'org-html-export-to-html nil t)
      (message "Enabled org html export on save for current buffer..."))))


(defun org-user/configure-gtd ()
  ;; Pilfered from https://emacs.cafe/emacs/orgmode/gtd/2017/06/30/orgmode-gtd.html
  ;; See also: http://www.cachestocaches.com/2016/9/my-workflow-org-agenda/
  ;;TODO: add @home context -- also see skip section of website linked above to show only first item from each project...
  (setq org-agenda-files '("~/notes/gtd/inbox.org"
                           "~/notes/gtd/gtd.org"
                           "~/notes/gtd/reminders.org"))
  (setq org-capture-templates '(("t" "Todo [inbox]" entry
                                 (file+headline "~/notes/gtd/inbox.org" "Tasks")
                                 "* TODO %i%?")
                                ("r" "Tickler" entry
                                 (file+headline "~/notes/gtd/reminders.org" "Reminders")
                                 "* %i%? \n %U")))
  (setq org-refile-targets '(("~/notes/gtd/gtd.org" :maxlevel . 3)
                             ("~/notes/gtd/someday.org" :level . 1)
                             ("~/notes/gtd/reminders.org" :maxlevel . 2)))
  (setq org-todo-keywords '((sequence "TODO(t)" "STARTED(s)" "WAITING(w)" "|" "DONE(d)" "CANCELLED(c)")))



  (defun org-current-is-todo ()
    (string= "TODO" (org-get-todo-state))))

(defun org-user/config ()
  ;; For interop, prefer visual to actual indentation
  (setq org-startup-indented t
        org-startup-folded nil)
  (add-hook 'org-mode-hook #'visual-line-mode)
  (setq org-src-fontify-natively t
        org-src-tab-acts-natively t)
  ;; Allow a., A. etc. for lists
  (setq org-list-allow-alphabetical t)
  (setq org-use-sub-superscripts "{}")

  (org-user/configure-babel)
  (org-user/configure-gtd)
  (org-user/configure-exports))

;; See https://github.com/alphapapa/org-sidebar/blob/master/examples.org
;; This is nice in theory, but more work required -- some conflicts with spacemacs keybindings?
(defun org-user/agenda-sidebar ()
  "Display my gtd + org-roam agenda sidebar."
  (interactive)
  (org-sidebar-ql
    (org-agenda-files)
    '(and (not (done))
          (or (deadline auto)
              (scheduled :to today)))
    :title "Agenda"
    )
  )
