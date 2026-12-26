;;;; CLI 起動スクリプト: sbcl --script run.lisp [引数...]

(require :asdf)

(let ((here (uiop:pathname-directory-pathname *load-truename*)))
  (asdf:load-asd (merge-pathnames "chip8-cl.asd" here))
  (asdf:load-system "chip8-cl"))

(uiop:quit (chip8:main))
