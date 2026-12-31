;;; nexus-eldoc-tests.el --- Tests for nexus-eldoc  -*- lexical-binding: t; -*-

;;; Code:

(require 'cl-lib)
(require 'ert)
(require 'nexus-eldoc)

(defconst nexus-eldoc-tests--registrations
  "(ns app.nexus (:require [nexus.registry :as nxr]))
(nxr/register-effect! :effects/save
  (fn [ctx store path value] (swap! store assoc-in path value)))
(nxr/register-effect! :effects/batched
  ^:nexus/batch
  (fn [_ store items] (run! prn items)))
(nxr/register-action! :actions/delay (fn [state ms actions] nil))
(nxr/register-action! :actions/named app.actions/handler)
(nxr/register-placeholder! :event/value (fn [data] nil))
")

(defun nexus-eldoc-tests--doc (text &optional setup)
  "Return the ElDoc string for TEXT, with point on the first keyword.
Call SETUP, when non-nil, in the source buffer before the lookup."
  (let ((root (file-name-as-directory (make-temp-file "nexus" t))) doc)
    (unwind-protect
        (progn
          (write-region nexus-eldoc-tests--registrations nil
                        (expand-file-name "nexus.cljc" root) nil 'quiet)
          (with-temp-buffer
            (clojure-mode)
            (insert text)
            (goto-char (point-min))
            (search-forward ":")
            (when setup (funcall setup))
            (cl-letf (((symbol-function 'project-current)
                       (lambda (&rest _) (cons 'transient root))))
              (nexus-eldoc (lambda (string &rest _) (setq doc string))))))
      (delete-directory root t))
    doc))

(ert-deftest nexus-eldoc-hides-implicit-arguments ()
  (should (equal (nexus-eldoc-tests--doc "[:effects/save [:a] 1]")
                 "[:effects/save path value]"))
  (should (equal (nexus-eldoc-tests--doc "[:actions/delay 10]")
                 "[:actions/delay ms actions]"))
  (should (equal (nexus-eldoc-tests--doc "[:event/value]") "[:event/value]")))

(ert-deftest nexus-eldoc-skips-metadata ()
  (should (equal (nexus-eldoc-tests--doc "[:effects/batched 1]")
                 "[:effects/batched items]")))

(ert-deftest nexus-eldoc-names-a-handler-that-is-not-inline ()
  (should (equal (nexus-eldoc-tests--doc "[:actions/named]")
                 ":actions/named -> app.actions/handler")))

(ert-deftest nexus-eldoc-is-silent-elsewhere ()
  (should-not (nexus-eldoc-tests--doc "{:effects/save 1}"))
  (should-not (nexus-eldoc-tests--doc "[:effects/unknown 1]")))

(ert-deftest nexus-eldoc-uses-the-buffer-local-exec-path ()
  (let ((path exec-path))
    (cl-letf (((default-value 'exec-path) nil))
      (should (equal (nexus-eldoc-tests--doc
                      "[:actions/delay 10]"
                      (lambda () (setq-local exec-path path)))
                     "[:actions/delay ms actions]")))))

(provide 'nexus-eldoc-tests)
;;; nexus-eldoc-tests.el ends here
