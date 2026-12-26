;;;; CHIP-8 機械。Fetch → Decode → Execute。
;;;;
;;;; 正本:
;;;; - 命令の意味: docs/CHIP-8-命令セット.md（mattmikolay / COSMAC）
;;;; - 状態の切り方と描画: docs/chip8-part1-仕様.md
;;;;
;;;; この最小コアが実行するのは次だけである。
;;;; 00E0 00EE 1NNN 2NNN 3XNN 4XNN 6XNN 7XNN ANNN DXYN EX9E EXA1
;;;; それ以外は UNKNOWN-OPCODE で止める。0NNN（RCA 1802 呼び出し）は実装しない。
;;;;
;;;; シフトと FX55/FX65 は未実装なので、COSMAC / SCHIP の差はまだ分岐に出ない。
;;;; 文書の正本は COSMAC 側である。

(in-package #:chip8)

(defconstant +display-width+ 64)
(defconstant +display-height+ 32)
(defconstant +memory-size+ 4096)
(defconstant +program-start+ #x200)
(defconstant +stack-depth+ 16)
(defconstant +register-count+ 16)
(defconstant +font-size+ 80)

(defparameter *font*
  (coerce
   '(
     #xF0 #x90 #x90 #x90 #xF0  ; 0
     #x20 #x60 #x20 #x20 #x70  ; 1
     #xF0 #x10 #xF0 #x80 #xF0  ; 2
     #xF0 #x10 #xF0 #x10 #xF0  ; 3
     #x90 #x90 #xF0 #x10 #x10  ; 4
     #xF0 #x80 #xF0 #x10 #xF0  ; 5
     #xF0 #x80 #xF0 #x90 #xF0  ; 6
     #xF0 #x10 #x20 #x40 #x40  ; 7
     #xF0 #x90 #xF0 #x90 #xF0  ; 8
     #xF0 #x90 #xF0 #x10 #xF0  ; 9
     #xF0 #x90 #xF0 #x90 #x90  ; A
     #xE0 #x90 #xE0 #x90 #xE0  ; B
     #xF0 #x80 #x80 #x80 #xF0  ; C
     #xE0 #x90 #x90 #x90 #xE0  ; D
     #xF0 #x80 #xF0 #x80 #xF0  ; E
     #xF0 #x80 #xF0 #x80 #x80) ; F
   '(simple-array (unsigned-byte 8) (*)))
  "数字 0–F。各 5 バイト。メモリ先頭へ置く。")

(define-condition unknown-opcode (error)
  ((opcode :initarg :opcode :reader unknown-opcode-opcode)
   (pc     :initarg :pc     :reader unknown-opcode-pc))
  (:report
   (lambda (condition stream)
     (format stream "未知のオペコード 0x~4,'0X（fetch 前 PC=0x~4,'0X）"
             (unknown-opcode-opcode condition)
             (unknown-opcode-pc condition))))
  (:documentation "このコアが実行しないオペコード。テストが落ちる方が、黙って進むよりよい。"))

(defun %unknown-opcode (opcode pc)
  (make-condition 'unknown-opcode
                  :opcode (logand opcode #xFFFF)
                  :pc     (logand pc #xFFFF)))

(defun %make-memory ()
  (make-array +memory-size+ :element-type '(unsigned-byte 8) :initial-element 0))

(defun %make-display ()
  (make-array (list +display-height+ +display-width+) :initial-element nil))

(defun %make-registers ()
  (make-array +register-count+ :element-type '(unsigned-byte 8) :initial-element 0))

(defun %make-stack ()
  (make-array +stack-depth+ :element-type '(unsigned-byte 16) :initial-element 0))

(defun %make-keys ()
  (make-array 16 :initial-element nil))

(defclass chip8 ()
  ((memory
    :accessor chip8-memory
    :initform (%make-memory))
   (display
    :accessor chip8-display
    :initform (%make-display))
   (v
    :accessor chip8-v
    :initform (%make-registers))
   (i
    :accessor chip8-i
    :initform 0)
   (pc
    :accessor chip8-pc
    :initform +program-start+)
   (stack
    :accessor chip8-stack
    :initform (%make-stack))
   (sp
    :accessor chip8-sp
    :initform 0)
   (delay
    :accessor chip8-delay
    :initform 0)
   (sound
    :accessor chip8-sound
    :initform 0)
   (keys
    :accessor chip8-keys
    :initform (%make-keys))
   (halted
    :accessor chip8-halted
    :initform nil)
   (last-opcode
    :accessor chip8-last-opcode
    :initform 0))
  (:documentation "メモリ・画面・レジスタ・入力を 1 つの機械に置く。"))

(defun %install-font (machine)
  (replace (chip8-memory machine) *font* :start1 0 :end1 +font-size+))

(defmethod initialize-instance :after ((machine chip8) &key)
  (%install-font machine))

(defun reset (machine)
  "MACHINE を初期状態に戻す。"
  (setf (chip8-memory machine)      (%make-memory)
        (chip8-display machine)     (%make-display)
        (chip8-v machine)           (%make-registers)
        (chip8-i machine)           0
        (chip8-pc machine)          +program-start+
        (chip8-stack machine)       (%make-stack)
        (chip8-sp machine)          0
        (chip8-delay machine)       0
        (chip8-sound machine)       0
        (chip8-keys machine)        (%make-keys)
        (chip8-halted machine)      nil
        (chip8-last-opcode machine) 0)
  (%install-font machine)
  machine)

(defun load-program (machine program &optional (address +program-start+))
  "MACHINE の ADDRESS に PROGRAM を置き、PC を ADDRESS にする。
PROGRAM がメモリ外にはみ出す場合はエラーを通知する。"
  (let ((end (+ address (length program))))
    (when (or (< address 0) (> end +memory-size+))
      (error "プログラムがメモリ外: 0x~3,'0X..0x~3,'0X" address end))
    (replace (chip8-memory machine) program :start1 address)
    (setf (chip8-pc machine) address))
  machine)

(defun set-key (machine key pressed)
  "KEY の押下状態を PRESSED にする。KEY は 0–F。"
  (unless (<= 0 key #xF)
    (error "キーは 0–F: ~A" key))
  (setf (aref (chip8-keys machine) key) (and pressed t))
  nil)

(defun pixel (machine x y)
  "X, Y の画素が点灯しているか。"
  (aref (chip8-display machine) y x))

(defun lit-pixels (machine)
  "点灯している画素を (X . Y) のリストで返す。順は Y、X の昇順。"
  (loop for y from 0 below +display-height+
        append (loop for x from 0 below +display-width+
                     when (aref (chip8-display machine) y x)
                       collect (cons x y))))

(defun render-text (machine &key (on "█") (off " "))
  "端末確認用。本番ログにはしない。"
  (with-output-to-string (stream)
    (loop for y from 0 below +display-height+
          do (unless (zerop y) (write-char #\Newline stream))
             (loop for x from 0 below +display-width+
                   do (write-string (if (aref (chip8-display machine) y x)
                                        on off)
                                    stream)))))

(defun tick-timers (machine)
  "60Hz 側。命令サイクルとは別。CLI は命令 N 回につき 1 回呼ぶ。"
  (when (> (chip8-delay machine) 0)
    (decf (chip8-delay machine)))
  (when (> (chip8-sound machine) 0)
    (decf (chip8-sound machine)))
  nil)

(defun cycle (machine)
  "命令を 1 つ実行し、オペコードを返す。タイマは減らさない。"
  (when (chip8-halted machine)
    (error (%unknown-opcode (chip8-last-opcode machine) (chip8-pc machine))))
  (let ((opcode (fetch machine)))
    (setf (chip8-last-opcode machine) opcode)
    (handler-case (execute machine opcode)
      (unknown-opcode (condition)
        (setf (chip8-halted machine) t)
        (error condition)))
    opcode))

(defun run (machine steps)
  "最大 STEPS 命令。未知命令で止まったら、実行済み命令数を返す。"
  (let ((done 0))
    (loop repeat steps
          do (handler-case (cycle machine)
               (unknown-opcode ()
                 (return done)))
             (incf done)
          finally (return done))))

(defun fetch (machine)
  (let ((pc (chip8-pc machine)))
    (when (or (< pc 0) (>= (+ pc 1) +memory-size+))
      (error (%unknown-opcode 0 pc)))
    (let ((hi (aref (chip8-memory machine) pc))
          (lo (aref (chip8-memory machine) (+ pc 1))))
      (setf (chip8-pc machine) (logand (+ pc 2) #xFFFF))
      (logior (ash hi 8) lo))))

(defun skip (machine)
  (setf (chip8-pc machine) (logand (+ (chip8-pc machine) 2) #xFFFF)))

(defun execute (machine opcode)
  (let ((op  (ldb (byte 4 12) opcode))
        (x   (ldb (byte 4 8) opcode))
        (y   (ldb (byte 4 4) opcode))
        (n   (ldb (byte 4 0) opcode))
        (nn  (ldb (byte 8 0) opcode))
        (nnn (ldb (byte 12 0) opcode)))
    (cond
      ((= opcode #x00E0) (cls machine))
      ((= opcode #x00EE) (ret machine))
      ((= op 1) (setf (chip8-pc machine) nnn))
      ((= op 2) (call machine nnn))
      ((= op 3) (when (= (aref (chip8-v machine) x) nn) (skip machine)))
      ((= op 4) (when (/= (aref (chip8-v machine) x) nn) (skip machine)))
      ((= op 6) (setf (aref (chip8-v machine) x) nn))
      ((= op 7) (setf (aref (chip8-v machine) x)
                      (logand (+ (aref (chip8-v machine) x) nn) #xFF)))
      ((= op #xA) (setf (chip8-i machine) nnn))
      ((= op #xD) (draw machine x y n))
      ((and (= op #xE) (= nn #x9E))
       (when (aref (chip8-keys machine)
                   (logand (aref (chip8-v machine) x) #xF))
         (skip machine)))
      ((and (= op #xE) (= nn #xA1))
       (when (not (aref (chip8-keys machine)
                        (logand (aref (chip8-v machine) x) #xF)))
         (skip machine)))
      (t
       (error (%unknown-opcode opcode (logand (- (chip8-pc machine) 2) #xFFFF)))))))

(defun cls (machine)
  (dotimes (y +display-height+)
    (dotimes (x +display-width+)
      (setf (aref (chip8-display machine) y x) nil))))

(defun call (machine nnn)
  (when (>= (chip8-sp machine) +stack-depth+)
    (error "コールスタックが溢れた"))
  (setf (aref (chip8-stack machine) (chip8-sp machine)) (chip8-pc machine))
  (incf (chip8-sp machine))
  (setf (chip8-pc machine) nnn))

(defun ret (machine)
  (when (<= (chip8-sp machine) 0)
    (error "空のコールスタックから戻ろうとした"))
  (decf (chip8-sp machine))
  (setf (chip8-pc machine) (aref (chip8-stack machine) (chip8-sp machine))))

(defun draw (machine x y n)
  "DXYN。開始座標だけ剰余。端はクリップ。画素は XOR。消したら VF=1。"
  (let* ((v       (chip8-v machine))
         (display (chip8-display machine))
         (memory  (chip8-memory machine))
         (vx (mod (aref v x) +display-width+))
         (vy (mod (aref v y) +display-height+)))
    (setf (aref v #xF) 0)
    (loop for row from 0 below n
          for py = (+ vy row)
          while (< py +display-height+)
          for sprite = (aref memory (logand (+ (chip8-i machine) row) #xFFF))
          do (loop for bit from 0 below 8
                   for px = (+ vx bit)
                   while (< px +display-width+)
                   when (logbitp (- 7 bit) sprite)
                     do (when (aref display py px)
                          (setf (aref v #xF) 1))
                        (setf (aref display py px) (not (aref display py px)))))))
