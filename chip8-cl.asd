(defsystem "chip8-cl"
  :description "CHIP-8 エミュレータ学習用の Common Lisp コア（ヘッドレス）"
  :version "0.1.0"
  :license "BSD-2-Clause"
  :serial t
  :components ((:module "src"
                :components ((:module "chip8"
                              :components ((:file "package")
                                           (:file "machine")
                                           (:file "demo")
                                           (:file "cli"))))))
  :in-order-to ((test-op (test-op "chip8-cl/tests"))))

(defsystem "chip8-cl/tests"
  :description "chip8-cl のテスト"
  :license "BSD-2-Clause"
  :depends-on ("chip8-cl")
  :serial t
  :pathname "tests"
  :components ((:file "test-harness")
               (:file "test-machine")
               (:file "test-cli"))
  :perform (test-op (operation component)
             (declare (ignore operation component))
             (uiop:symbol-call :chip8/tests :run-tests :fail-on-error t)))
