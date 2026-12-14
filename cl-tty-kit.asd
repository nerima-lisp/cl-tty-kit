;;; This form comes FIRST, before any other form. ASDF binds *package* to
;;; ASDF-USER only for a file it loads itself; read any other way — a REPL
;;; `load`, an editor evaluating the buffer, flake.nix parsing :version — the
;;; file is read in whatever package happens to be current, and an unqualified
;;; symbol then fails to read at all. Saying it makes the file self-contained.
;;; See PACKAGE_STANDARD.org "asd の書き方".
(in-package #:asdf-user)

;; nerima-lisp/cl-prolog-kit and nerima-lisp/cl-weave (see docs/src/guide/logic-engine.org
;; and t/sgr-prolog-oracle-test.lisp) are both used only by :CL-TTY-KIT/TEST below --
;; cl-prolog-kit as a differential-testing oracle cross-checking the hand-written
;; SGR/CSI decoders, cl-weave as the test framework -- never by :CL-TTY-KIT
;; itself; those two stay test-only regardless of what :CL-TTY-KIT's own
;; :DEPENDS-ON grows to (see the note on its :DEPENDS-ON below). Neither is
;; distributed by Quicklisp; `nix develop`/`nix build`/`nix flake check`
;; resolve both from this project's flake inputs onto CL_SOURCE_REGISTRY (see
;; flake.nix), which :INHERIT-CONFIGURATION below picks up. This system
;; registers its own directory tree before its :DEPENDS-ON is resolved, the
;; same way scripts/bootstrap.lisp does for every project script -- this makes
;; plain (asdf:load-system :cl-tty-kit) work standalone, independent of
;; whichever script or REPL loads this file first.
;;
;; This registers the directory through ASDF:*CENTRAL-REGISTRY*, NOT through
;; ASDF:INITIALIZE-SOURCE-REGISTRY. The latter replaces the source registry
;; outright, and :INHERIT-CONFIGURATION inherits the environment and user
;; configuration -- not a registry a caller has already installed
;; programmatically. Loading this file therefore used to erase the caller's
;; registry:
;;
;;   (asdf:initialize-source-registry '(:source-registry (:tree "/a/") ...))
;;   (asdf:initialize-source-registry '(:source-registry (:tree "/b/") ...))
;;   ;; systems under /a/ are now unfindable
;;
;; cl-cc-javascript hit this for real. Its cl-cc-repl system depends on
;; :CL-TTY-KIT and then :CL-BOUNDARY-KIT, so loading this file dropped the
;; entry that would have resolved the very next name in its own :DEPENDS-ON,
;; and the build failed with `Component :CL-BOUNDARY-KIT not found`. Under
;; CL_SOURCE_REGISTRY the damage is invisible, because an environment-provided
;; registry *is* inherited -- which is why nix builds here never showed it.
;;
;; Pushing onto *CENTRAL-REGISTRY* is additive and destroys nothing. ASDF
;; consults it before the source registry, so standalone
;; (asdf:load-system :cl-tty-kit) still works from a bare image.
(eval-when (:compile-toplevel :load-toplevel :execute)
  (pushnew (uiop:pathname-directory-pathname *load-truename*)
           asdf:*central-registry*
           :test #'equal))

;;; System names are written as STRINGS, not #:symbols or :keywords: a string
;;; does not depend on the reader's package state at the moment this file is
;;; read, and it keeps `grep '"cl-tty-kit/test"'` reliable across the org.
(asdf:defsystem "cl-tty-kit"
  :description "A small Common Lisp terminal toolkit."
  :author "takeokunn <bararararatty@gmail.com>"
  :maintainer "takeokunn <bararararatty@gmail.com>"
  :license "MIT"
  :version "1.10.0"
  :homepage "https://github.com/nerima-lisp/cl-tty-kit"
  :bug-tracker "https://github.com/nerima-lisp/cl-tty-kit/issues"
  :source-control (:git "https://github.com/nerima-lisp/cl-tty-kit.git")
  ;; cl-codec-kit: src/utf8.lisp delegates its UTF-8 codec to it instead of
  ;; hand-rolling the decode/encode algorithms itself, so this was already no
  ;; longer a dependency-free package before this note was written. This
  ;; :DEPENDS-ON is not held to an unconditional dependency-free constraint --
  ;; other nerima-lisp org packages (siblings under the nerima-lisp GitHub
  ;; org) may be added here when one replaces
  ;; hand-rolled logic in this codebase, the same way cl-codec-kit did for the
  ;; UTF-8 codec. SB-POSIX is still bundled with SBCL and loaded directly by
  ;; the SBCL-only raw-mode implementation, so it stays out of :DEPENDS-ON to
  ;; avoid an ASDF source-registry scan merely to locate an already installed
  ;; contrib. cl-concurrent-kit: src/raw-mode.lisp takes its mutex from it
  ;; instead of calling SB-THREAD directly, for the same reason -- one named
  ;; vocabulary for the wrapper this package exists to provide rather than
  ;; reaching past it. src/sixel.lisp and src/kitty-image.lisp also use it
  ;; directly (EXECUTOR-MAP) to parallelize color quantization, sixel band
  ;; encoding, and kitty APC-chunk base64 encoding across worker threads when
  ;; a caller opts in with FORMAT-SIXEL's or ANSI-KITTY-IMAGE's :EXECUTOR
  ;; argument.
  :depends-on ("cl-codec-kit" "cl-concurrent-kit")
  :serial t
  :components ((:file "src/package")
               (:file "src/conditions")
               (:file "src/condition-types")
               (:file "src/clamp")
               (:file "src/string-empty")
               (:file "src/utf8")
               (:file "src/char-width-data")
               (:file "src/char-width")
               (:file "src/grapheme-data")
               (:file "src/grapheme")
               (:file "src/text-layout")
               (:file "src/text-wrap")
               (:file "src/color")
               (:file "src/color-space")
               (:file "src/format")
               (:file "src/rect")
               (:file "src/layout")
               (:file "src/entity")
               (:file "src/ansi")
               (:file "src/ansi-style")
               (:file "src/ansi-control")
               (:file "src/ansi-osc")
               (:file "src/ansi-shell-integration")
               (:file "src/sixel")
               (:file "src/kitty-image")
               (:file "src/raw-mode")
               (:file "src/raw-mode-sbcl")
               (:file "src/terminal-size")
               (:file "src/session")
               (:file "src/key-tables")
               (:file "src/keys")
               (:file "src/mouse")
               (:file "src/csi-field-parsing")
               (:file "src/keys-decode-internals")
               (:file "src/keys-decode")
               (:file "src/terminal-reports")
               (:file "src/input-state")
               (:file "src/input-decode-internals")
               (:file "src/input-decode")
               (:file "src/input-poll")
               (:file "src/cell")
               (:file "src/screen")
               (:file "src/screen-regions")
               (:file "src/sprite")
               (:file "src/box")
               (:file "src/screen-text")
               (:file "src/cursor")
               (:file "src/render-style")
               (:file "src/sgr-parse")
               (:file "src/render-commands")
               (:file "src/render-diff-plan")
               (:file "src/render-diff")
               (:file "src/render")
               (:file "src/renderer")
               (:file "src/tick-loop")
               (:file "src/pty")
               (:file "src/pty-fd")
               (:file "src/input-monitor"))
  ;; Mandatory. Without it `asdf:test-system "cl-tty-kit"` reaches only the
  ;; :perform below; the delegation states, in the one place ASDF looks, that
  ;; the test system is what test-op is about. See PACKAGE_STANDARD.org.
  :in-order-to ((test-op (test-op "cl-tty-kit/test")))
  :perform (asdf:test-op (op system)
             (declare (ignore op system))
             (asdf:load-system :cl-tty-kit/test)
             (uiop:symbol-call :cl-tty-kit/test :run-tests)))

(asdf:defsystem "cl-tty-kit/test"
  :description "Tests for cl-tty-kit."
  :author "takeokunn <bararararatty@gmail.com>"
  :maintainer "takeokunn <bararararatty@gmail.com>"
  :license "MIT"
  :version "1.10.0"
  :homepage "https://github.com/nerima-lisp/cl-tty-kit"
  :bug-tracker "https://github.com/nerima-lisp/cl-tty-kit/issues"
  :source-control (:git "https://github.com/nerima-lisp/cl-tty-kit.git")
  :serial t
  :depends-on (#:cl-tty-kit #:cl-prolog-kit #:cl-weave)
  :components ((:file "t/package")
               (:file "t/helpers-package-data")
               (:file "t/suite")
               (:file "t/package-introspection-test")
               (:file "t/package-readme-test")
               (:file "t/ansi-test")
               (:file "t/conditions-test")
               (:file "t/helpers-prolog-cases")
               (:file "t/helpers-prolog")
               (:file "t/prolog-queries-test")
               (:file "t/prolog-unification-test")
               (:file "t/prolog-primitives-test")
               (:file "t/prolog-db-test")
               (:file "t/text-layout-test")
               (:file "t/grapheme-test")
               (:file "t/color-test")
               (:file "t/format-test")
               (:file "t/rect-test")
               (:file "t/entity-test")
               (:file "t/keys-test")
               (:file "t/helpers-input-data")
               (:file "t/input-test")
               (:file "t/mouse-test")
               (:file "t/utf8-test")
               (:file "t/raw-mode-test")
               (:file "t/session-test")
               (:file "t/pty-test")
               (:file "t/input-monitor-test")
               (:file "t/input-monitor-revision-test")
               (:file "t/input-monitor-v190-test")
               (:file "t/screen-test")
               (:file "t/screen-mutation-test")
               (:file "t/box-test")
               (:file "t/sprite-test")
               (:file "t/render-examples-test")
               (:file "t/render-core-test")
               (:file "t/sgr-prolog-oracle-test")
               (:file "t/render-diff-test")
               (:file "t/renderer-test")
               (:file "t/tick-loop-test")
               (:file "t/cursor-test")
               (:file "t/properties-test")
               (:file "t/shell-integration-test")
               (:file "t/terminal-reports-test")))
