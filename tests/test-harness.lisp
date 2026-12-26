;;;; 依存なしの最小テストランナー。

(defpackage #:chip8/tests
  (:use #:cl #:chip8)
  (:export #:run-tests))

(in-package #:chip8/tests)

(defvar *tests* nil
  "登録済みテスト (名前 . 関数) のリスト。新しいものが先頭。")

(defmacro deftest (name &body body)
  `(progn
     (defun ,name ()
       ,@body)
     (setf *tests* (delete ,(string name) *tests* :key #'car :test #'string=))
     (push (cons ,(string name) #',name) *tests*)
     ',name))

(defun %fail (message)
  (error "~A" message))

(defmacro is (form &optional (message (format nil "not true: ~S" form)))
  `(unless ,form
     (%fail ,message)))

(defmacro is-equal (expected form)
  `(let ((expected-value ,expected)
         (actual-value ,form))
     (unless (equal expected-value actual-value)
       (%fail (format nil "expected ~S~%     but got ~S"
                      expected-value actual-value)))))

(defmacro is-equalp (expected form)
  `(let ((expected-value ,expected)
         (actual-value ,form))
     (unless (equalp expected-value actual-value)
       (%fail (format nil "expected ~S~%     but got ~S"
                      expected-value actual-value)))))

(defmacro is-in (needle haystack)
  `(let ((needle-value ,needle)
         (haystack-value ,haystack))
     (unless (search needle-value haystack-value)
       (%fail (format nil "expected ~S to contain ~S"
                      haystack-value needle-value)))))

(defun run-tests (&key fail-on-error)
  "登録済みの全テストを実行し、失敗数を返す。
FAIL-ON-ERROR が真なら失敗時にエラーを通知する。"
  (let ((passed 0)
        (failed 0))
    (dolist (test (reverse *tests*))
      (destructuring-bind (name . function) test
        (handler-case
            (progn
              (funcall function)
              (incf passed)
              (format t "  ok   ~A~%" name))
          (error (condition)
            (incf failed)
            (format t "  FAIL ~A~%       ~A~%" name condition)))))
    (format t "~%tests: ~D passed, ~D failed~%" passed failed)
    (when (and fail-on-error (/= failed 0))
      (error "~D test(s) failed." failed))
    failed))
