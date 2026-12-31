;;; clojure-sibling-tests.el --- Tests for clojure-sibling  -*- lexical-binding: t; -*-

;;; Code:

(require 'cl-lib)
(require 'ert)
(require 'clojure-sibling)

(defun clojure-sibling-tests--visit (command from files &optional choose)
  "Return the file that COMMAND visits from FROM, relative to the project root.
FILES exist in the project, whose checkout is below a src directory.
CHOOSE replaces the prompt: it gets the candidates, or the file to create."
  (let* ((top (file-name-as-directory (make-temp-file "sibling" t)))
         (root (expand-file-name "src/checkout/" top))
         visited)
    (unwind-protect
        (progn
          (dolist (file files)
            (let ((path (expand-file-name file root)))
              (make-directory (file-name-directory path) t)
              (write-region "" nil path nil 'quiet)))
          (cl-letf (((symbol-function 'project-current)
                     (lambda (&rest _) (cons 'transient root)))
                    ((symbol-function 'find-file)
                     (lambda (file &rest _) (setq visited file)))
                    ((symbol-function 'completing-read)
                     (lambda (_prompt candidates &rest _) (funcall choose candidates)))
                    ((symbol-function 'read-file-name)
                     (lambda (_prompt _dir _default _match initial &rest _)
                       (funcall choose initial))))
            (with-temp-buffer
              (setq buffer-file-name (expand-file-name from root))
              (unwind-protect (funcall command)
                (setq buffer-file-name nil))))
          (file-relative-name visited root))
      (delete-directory top t))))

(ert-deftest clojure-sibling-switches-between-source-and-test ()
  (let ((files '("src/a/b.cljc" "test/a/b_test.clj")))
    (should (equal (clojure-sibling-tests--visit
                    #'clojure-sibling-toggle-test "src/a/b.cljc" files)
                   "test/a/b_test.clj"))
    (should (equal (clojure-sibling-tests--visit
                    #'clojure-sibling-toggle-test "test/a/b_test.clj" files)
                   "src/a/b.cljc"))))

(ert-deftest clojure-sibling-finds-scenes-in-both-layouts ()
  (dolist (scene '("portfolio/a/b_scenes.cljs" "portfolio/src/a/b_scenes.cljs"))
    (let ((files (list "src/a/b.cljc" scene)))
      (should (equal (clojure-sibling-tests--visit
                      #'clojure-sibling-toggle-scene "src/a/b.cljc" files)
                     scene))
      (should (equal (clojure-sibling-tests--visit
                      #'clojure-sibling-toggle-scene scene files)
                     "src/a/b.cljc")))))

(ert-deftest clojure-sibling-asks-when-several-exist ()
  (should (equal (clojure-sibling-tests--visit
                  #'clojure-sibling-toggle-test "src/a.cljc"
                  '("src/a.cljc" "test/a_test.clj" "test/a_test.cljs")
                  (lambda (candidates)
                    (should (= 2 (length candidates)))
                    (cadr candidates)))
                 "test/a_test.cljs")))

(ert-deftest clojure-sibling-offers-to-create-the-first-candidate ()
  (should (equal (clojure-sibling-tests--visit
                  #'clojure-sibling-toggle-test "src/a.clj" '("src/a.clj") #'identity)
                 "test/a_test.clj")))

(ert-deftest clojure-sibling-rejects-a-file-without-a-rule ()
  (should-error (clojure-sibling-tests--visit
                 #'clojure-sibling-toggle-test "dev/user.clj" '("dev/user.clj"))
                :type 'user-error))

(provide 'clojure-sibling-tests)
;;; clojure-sibling-tests.el ends here
