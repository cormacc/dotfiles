;;; clojure-pairs-tests.el --- Tests for clojure-pairs  -*- lexical-binding: t; -*-

;;; Code:

(require 'cl-lib)
(require 'ert)
(require 'clojure-pairs)

(defun clojure-pairs-tests--drag (text count)
  "Return TEXT after a drag of COUNT places, with | for point before and after."
  (with-temp-buffer
    (clojure-mode)
    (setq indent-tabs-mode nil)
    (insert text)
    (goto-char (point-min))
    (search-forward "|")
    (delete-char -1)
    (cl-letf (((symbol-function 'lispyville-drag-forward)
               (lambda (&rest _) (insert "<lispyville>"))))
      (clojure-pairs-drag-forward count))
    (insert "|")
    (buffer-string)))

(ert-deftest clojure-pairs-moves-a-map-entry ()
  (should (equal (clojure-pairs-tests--drag "{:a| 1\n :b 2\n :c 3}" 1)
                 "{:b 2\n :a| 1\n :c 3}"))
  (should (equal (clojure-pairs-tests--drag "{:a 1\n :b 2\n :c |3}" -2)
                 "{:c |3\n :a 1\n :b 2}"))
  (should (equal (clojure-pairs-tests--drag "{:a |1, :b 2}" 1)
                 "{:b 2, :a |1}")))

(ert-deftest clojure-pairs-moves-a-binding ()
  (should (equal (clojure-pairs-tests--drag "(let [|a 1\n      b 2]\n  a)" 1)
                 "(let [b 2\n      |a 1]\n  a)"))
  (should (equal (clojure-pairs-tests--drag "(for [x xs :let [|a 1 b 2]] a)" 1)
                 "(for [x xs :let [b 2 |a 1]] a)")))

(ert-deftest clojure-pairs-treats-a-delimiter-as-its-form ()
  (should (equal (clojure-pairs-tests--drag "{:a [1|]\n :b 2}" 1)
                 "{:b 2\n :a [1|]}"))
  (should (equal (clojure-pairs-tests--drag "{:a |{:x 1}\n :b 2}" 1)
                 "{:b 2\n :a |{:x 1}}")))

(ert-deftest clojure-pairs-takes-comments-along ()
  (should (equal (clojure-pairs-tests--drag
                  "{;; about a\n :a| 1\n ;; about b\n :b 2}" 1)
                 "{;; about b\n :b 2\n ;; about a\n :a| 1}"))
  (should (equal (clojure-pairs-tests--drag "{:a| 1 ; one\n :b 2}" 1)
                 "{:b 2\n :a| 1 ; one\n }"))
  (should (equal (clojure-pairs-tests--drag "{:a| 1 :b 2 ; two\n }" 1)
                 "{:b 2 ; two\n :a| 1\n }")))

(ert-deftest clojure-pairs-indents-a-value-at-its-new-column ()
  (should (equal (clojure-pairs-tests--drag "{:a| {:x 1\n     :y 2}\n :long 3}" 1)
                 "{:long 3\n :a| {:x 1\n     :y 2}}"))
  (should (equal (clojure-pairs-tests--drag "{:long 3 :a| {:x 1\n             :y 2}}" -1)
                 "{:a| {:x 1\n     :y 2} :long 3}")))

(ert-deftest clojure-pairs-reads-metadata-and-tags-with-their-form ()
  (should (equal (clojure-pairs-tests--drag "(let [^String |a 1\n      b #inst \"2026\"] a)" 1)
                 "(let [b #inst \"2026\"\n      ^String |a 1] a)")))

(ert-deftest clojure-pairs-leaves-other-forms-to-lispyville ()
  (dolist (text '("[|a b]" "#{|a b}" "(f |a b)" "(defn f [|a b] a)" "{:k [|a b]}"))
    (should (string-search "<lispyville>" (clojure-pairs-tests--drag text 1)))))

(ert-deftest clojure-pairs-refuses-without-a-change ()
  (dolist (case '(("{:a| 1}" 1) ("{:a| 1\n :b 2}" 2) ("{:a| 1 :b}" 1)
                  ("{:a| 1 #_:b #_2 :c 3}" 1)))
    (with-temp-buffer
      (clojure-mode)
      (insert (car case))
      (goto-char (point-min))
      (search-forward "|")
      (delete-char -1)
      (let ((before (buffer-string)))
        (should-error (clojure-pairs-drag-forward (cadr case)) :type 'user-error)
        (should (equal (buffer-string) before))))))

(provide 'clojure-pairs-tests)
;;; clojure-pairs-tests.el ends here
