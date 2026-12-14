(in-package #:cl-tty-kit/test)

;;;; Keep the documented API and example list aligned with the package and
;;;; examples.

(defun %doc-string (relative-path)
  (uiop:read-file-string (cl-tty-kit/bootstrap:project-pathname relative-path)))

(defun %source-blocks (org)
  "Return each Org source block in ORG as a plist of :SECTION (the
enclosing `* ` heading), :LANGUAGE, and :BODY."
  (let ((blocks '())
        (section nil)
        (in-block-p nil)
        (block-language nil)
        (block-lines '()))
    (with-input-from-string (stream org)
      (loop for line = (read-line stream nil nil)
            while line
            do (cond
                 ((and (not in-block-p)
                       (> (length line) 2)
                       (string= "* " (subseq line 0 2)))
                  (setf section line))
                 ((and (not in-block-p)
                       (>= (length line) 11)
                       (string-equal "#+begin_src" (subseq line 0 11)))
                  (setf in-block-p t
                        block-language (string-trim " " (subseq line 11))
                        block-lines '()))
                 ((and in-block-p
                       (string-equal "#+end_src" (string-trim " " line)))
                  (push (list :section section
                              :language block-language
                              :body (format nil "~{~A~^~%~}" (nreverse block-lines)))
                        blocks)
                  (setf in-block-p nil
                        block-language nil
                        block-lines '()))
                 (in-block-p
                  (push line block-lines)))))
    (nreverse blocks)))

(defun %section-block-bodies (org section language)
  (loop for block in (%source-blocks org)
        when (and (equal (getf block :section) section)
                  (string= (getf block :language) language))
          collect (getf block :body)))

(defun %language-block-bodies (org language)
  (loop for block in (%source-blocks org)
        when (string= (getf block :language) language)
          collect (getf block :body)))

(defun %inline-code-spans (org)
  "Every =...= or ~...~ span in ORG, upcased. Spans inside source blocks are
included too; that is harmless, because this only ever answers \"is this symbol
mentioned on the page?\"."
  (let ((spans '())
        (position 0))
    (with-input-from-string (stream org)
      (loop for line = (read-line stream nil nil)
            while line
            do (setf position 0)
               (loop
                 (let ((open (position-if
                               (lambda (character)
                                 (or (char= character #\=) (char= character #\~)))
                               line :start position)))
                   (unless open (return))
                   (let ((close (position (char line open) line :start (1+ open))))
                     (unless close (return))
                     (push (string-upcase (subseq line (1+ open) close)) spans)
                     (setf position (1+ close)))))))
    (nreverse spans)))

(defun %snippet-contains-p (snippet fragment)
  (not (null (search fragment snippet))))

(defun %some-snippet-contains-all-p (snippets fragments)
  (some (lambda (snippet)
          (every (lambda (fragment) (%snippet-contains-p snippet fragment))
                 fragments))
        snippets))

(defun %filesystem-example-script-files ()
  (let* ((project-root (cl-tty-kit/bootstrap:project-root))
         (example-paths (directory (merge-pathnames #P"examples/*.lisp" project-root))))
    (sort (loop for path in example-paths
                for relative = (enough-namestring path project-root)
                unless (string= relative "examples/bootstrap.lisp")
                  collect relative)
          #'string<)))

(defun %split-org-row (row)
  "Split a `| a | b |` table row into its trimmed cell strings."
  (let ((cells '())
        (start 1))
    (loop
      (let ((bar (position #\| row :start start)))
        (unless bar (return))
        (push (string-trim " " (subseq row start bar)) cells)
        (setf start (1+ bar))))
    (nreverse cells)))

(defun %examples-doc-entries (examples-doc)
  "Parse the two-column table rows out of docs/src/guide/examples.org into an alist of
(\"examples/name.lisp\" . summary), sorted by path. Org code markers are
stripped from the summary so the page may format symbol names as code while
still matching the plain summary registered in scripts/example-files.lisp."
  (let ((entries '()))
    (with-input-from-string (stream examples-doc)
      (loop for line = (read-line stream nil nil)
            while line
            do (let ((trimmed (string-trim " " line)))
                 (when (and (plusp (length trimmed))
                            (char= #\| (char trimmed 0)))
                   (let ((cells (%split-org-row trimmed)))
                     (when (= 2 (length cells))
                       (let ((file (string-trim "=~ " (first cells)))
                             (summary (string-trim " " (remove #\~ (remove #\= (second cells))))))
                         (when (and (> (length file) 5)
                                    (string= ".lisp" (subseq file (- (length file) 5))))
                           (push (cons (concatenate 'string "examples/" file) summary)
                                 entries)))))))))
    (sort (nreverse entries) #'string< :key #'car)))

(describe "API reference coverage (docs/src/reference/api.org)"
  (let* ((pkg (find-package :cl-tty-kit))
         (external-symbols (%package-external-symbol-names pkg))
         (api-spans (%inline-code-spans (%doc-string "docs/src/reference/api.org"))))
    (dolist (symbol-name external-symbols)
      (it (format nil "~A is documented" symbol-name)
        (expect (member symbol-name api-spans :test #'string=))))))

(describe "example registration (examples/ vs scripts/example-files.lisp vs docs/src/guide/examples.org)"
  (let* ((examples-doc (%doc-string "docs/src/guide/examples.org"))
         (registered-example-files (sort (copy-list (cl-user::example-script-files)) #'string<))
         (filesystem-example-files (%filesystem-example-script-files))
         (doc-entries (%examples-doc-entries examples-doc)))
    (it "scripts/example-files.lisp registers every runnable example exactly once"
      (expect registered-example-files :to-equal filesystem-example-files))
    ;; Counting as well as looking each one up catches the reverse drift: an
    ;; example deleted from examples/ but left behind in the table.
    (it "docs/src/guide/examples.org lists exactly as many examples as are registered"
      (expect (length doc-entries) :to-be (length registered-example-files)))
    (dolist (example registered-example-files)
      (let ((summary (cl-user::example-summary example)))
        (it (format nil "~A is documented with a matching summary" example)
          (let ((entry (assoc example doc-entries :test #'string=)))
            (expect entry)
            (expect (cdr entry) :to-equal summary)))))))

(describe "development command docs (docs/src/project/development.org)"
  (let ((development-doc (%doc-string "docs/src/project/development.org")))
    (dolist (command +expected-development-commands+)
      (it (format nil "~A is documented" command)
        (expect (%snippet-contains-p development-doc command))))))

(describe "README.org Quick Start"
  (let* ((readme (%doc-string "README.org"))
         (quick-start-snippets (%section-block-bodies readme "* Quick Start" "lisp")))
    ;; The README is the entry point, so it gets exactly one runnable example.
    ;; More than one means it is drifting back into being the manual.
    (it "contains exactly one Lisp snippet"
      (expect (length quick-start-snippets) :to-be 1))
    (it "the snippet includes every expected fragment"
      (dolist (fragment +expected-quick-start-fragments+)
        (expect (%snippet-contains-p (first quick-start-snippets) fragment))))))

(describe "docs/src/guide/input-decoding.org examples"
  ;; Matched against any Lisp block on the page rather than a fixed position,
  ;; so reordering or adding examples does not break the check.
  (let ((snippets (%language-block-bodies (%doc-string "docs/src/guide/input-decoding.org") "lisp")))
    (it "shows the streaming decoder example"
      (expect (%some-snippet-contains-all-p snippets +expected-streaming-fragments+)))
    (it "shows the bracketed-paste example"
      (expect (%some-snippet-contains-all-p snippets +expected-paste-fragments+)))))
