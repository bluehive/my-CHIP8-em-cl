;;;; テスト実行スクリプト: sbcl --script run-tests.lisp

(require :asdf)

(let ((here (uiop:pathname-directory-pathname *load-truename*)))
  (asdf:load-asd (merge-pathnames "chip8-cl.asd" here))
  (asdf:load-system "chip8-cl/tests"))

(uiop:quit (if (zerop (chip8/tests:run-tests)) 0 1))
