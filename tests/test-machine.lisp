;;;; Part 1 の最小テスト。ROM ファイルは読まない。画素が点灯しているかを見る。

(in-package #:chip8/tests)

(defun word (opcode)
  "OPCODE を 2 バイトのビッグエンディアン列にする。"
  (make-array 2 :element-type '(unsigned-byte 8)
                :initial-contents (list (ldb (byte 8 8) opcode)
                                        (ldb (byte 8 0) opcode))))

(defun program (&rest opcodes)
  (apply #'concatenate '(simple-array (unsigned-byte 8) (*))
         (mapcar #'word opcodes)))

(deftest test-font-sits-at-the-start-of-memory
  (let ((machine (make-instance 'chip8)))
    (is-equalp *font* (subseq (chip8-memory machine) 0 (length *font*)))
    (is-equal +program-start+ (chip8-pc machine))))

(deftest test-face-sprite-lights-the-expected-pixels
  (let ((machine (make-instance 'chip8)))
    (load-face machine)
    (is-equal +code-address+ (chip8-pc machine))
    (is-equalp *face* (subseq (chip8-memory machine) +program-start+ (+ +program-start+ 5)))
    (is-equal 4 (run machine 4))
    (is-equal 8 (aref (chip8-v machine) 1))
    (is-equal 4 (aref (chip8-v machine) 2))
    (is-equal 0 (aref (chip8-v machine) #xF))
    (let ((expected nil))
      (loop for row from 0 below (length *face*)
            for byte = (aref *face* row)
            do (loop for bit from 0 below 8
                     when (logbitp (- 7 bit) byte)
                       do (push (cons (+ 8 bit) (+ 4 row)) expected)))
      (is-equal (nreverse expected) (lit-pixels machine)))
    (let* ((text (render-text machine :on "#" :off "."))
           (lines (uiop:split-string text :separator '(#\Newline))))
      (is-in "####" (nth 4 lines)))))

(deftest test-collision-sets-vf-and-xor-clears
  (let ((machine (make-instance 'chip8)))
    (setf (aref (chip8-memory machine) #x300) #x80)
    (load-program machine (program #x6100 #x6200 #xA300 #xD011 #xD011))
    (run machine 4)
    (is (pixel machine 0 0))
    (is-equal 0 (aref (chip8-v machine) #xF))
    (cycle machine)
    (is (not (pixel machine 0 0)))
    (is-equal 1 (aref (chip8-v machine) #xF))))

(deftest test-draw-clips-at-the-edge
  (let ((machine (make-instance 'chip8)))
    (setf (aref (chip8-memory machine) #x300) #xFF)
    ;; LD V1,62 / LD V0,0 / LD I,0x300 / DRW V1,V0,1
    (load-program machine (program #x613E #x6000 #xA300 #xD101))
    (run machine 4)
    (is (pixel machine 62 0))
    (is (pixel machine 63 0))
    (is-equal 2 (length (lit-pixels machine)))))

(deftest test-call-and-ret
  (let ((machine (make-instance 'chip8)))
    ;; 0x200: CALL 0x206 / LD V1,1 / JP 0x204
    ;; 0x206: LD V1,9 / RET
    (load-program machine (program #x2206 #x6101 #x1204 #x6109 #x00EE))
    (run machine 3)
    (is-equal 9 (aref (chip8-v machine) 1))
    (is-equal 0 (chip8-sp machine))
    (cycle machine)
    (is-equal 1 (aref (chip8-v machine) 1))))

(deftest test-add-wraps-without-carry
  (let ((machine (make-instance 'chip8)))
    (load-program machine (program #x61FF #x7102))
    (run machine 2)
    (is-equal 1 (aref (chip8-v machine) 1))
    (is-equal 0 (aref (chip8-v machine) #xF))))

(deftest test-cls
  (let ((machine (make-instance 'chip8)))
    (setf (aref (chip8-display machine) 0 0) t)
    (load-program machine (program #x00E0))
    (cycle machine)
    (is (null (lit-pixels machine)))))

(deftest test-skip-equal-and-not-equal
  (let ((machine (make-instance 'chip8)))
    ;; V1=1, SE V1,1 → skip LD V2,9, then LD V2,3
    (load-program machine (program #x6101 #x3101 #x6209 #x6203))
    (run machine 3)
    (is-equal 3 (aref (chip8-v machine) 2))))

(deftest test-unknown-opcode-stops
  (let ((machine (make-instance 'chip8))
        (caught nil))
    (load-program machine (program #x8000))
    (handler-case (cycle machine)
      (unknown-opcode (condition)
        (setf caught condition)))
    (is caught "unknown-opcode が通知されなかった")
    (is-equal #x8000 (unknown-opcode-opcode caught))
    (is (chip8-halted machine))))

(deftest test-skip-if-key
  (let ((machine (make-instance 'chip8)))
    (set-key machine #xA t)
    ;; LD V1, 0xA / SKP V1 / LD V2, 1 / LD V2, 2
    (load-program machine (program #x610A #xE19E #x6201 #x6202))
    (run machine 3)
    (is-equal 2 (aref (chip8-v machine) 2)))
  (let ((fresh (make-instance 'chip8)))
    ;; キーを押していない。SKP はスキップしないので LD V2,1 が実行され、次の LD V2,2 で上書きされる。
    (load-program fresh (program #x610A #xE19E #x6201))
    (run fresh 3)
    (is-equal 1 (aref (chip8-v fresh) 2))))

(deftest test-skip-if-key-not-pressed
  (let ((machine (make-instance 'chip8)))
    (load-program machine (program #x610A #xE1A1 #x6201 #x6202))
    (run machine 3)
    (is-equal 2 (aref (chip8-v machine) 2))))
