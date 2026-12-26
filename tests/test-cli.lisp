;;;; 起動手順の確認。画素の合格は test-machine 側。ここは入口だけ見る。

(in-package #:chip8/tests)

(defparameter *root* (asdf:system-source-directory "chip8-cl"))

(defun read-bytes (path)
  (with-open-file (in path :direction :input
                       :element-type '(unsigned-byte 8))
    (let ((buffer (make-array (file-length in)
                              :element-type '(unsigned-byte 8))))
      (read-sequence buffer in)
      buffer)))

(deftest test-builtin-demo-prints-a-face
  (let ((code nil)
        (text nil))
    (setf text (with-output-to-string (*standard-output*)
                 (setf code (main '()))))
    (is-equal 0 code)
    (is-in "組み込み顔デモ" text)
    (is-in "████" text)
    (is-in "█  █" text)))

(deftest test-rom-file-matches-builtin
  (let ((path (merge-pathnames "roms/face.ch8" *root*)))
    (is-equalp (face-rom) (read-bytes path))))

(deftest test-help-exits-zero
  (let ((code nil)
        (text nil))
    (setf text (with-output-to-string (*standard-output*)
                 (setf code (main '("--help")))))
    (is-equal 0 code)
    (is-in "usage: chip8" text)
    (is-in "--steps" text)
    (is-in "--timer-every" text)))
