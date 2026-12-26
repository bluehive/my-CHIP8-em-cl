;;;; ヘッドレス起動。画素はテキストで出す。キーは対話では取らない。

(in-package #:chip8)

(defconstant +instructions-per-timer+ (floor 700 60)
  "目安は 1 秒に約 700 命令、タイマは 60Hz。ここは命令 N 回につきタイマ 1 回。")

(defun %parse-decimal (text option)
  (handler-case (parse-integer text :radix 10)
    (error ()
      (error "~A の値が整数でない: ~S" option text))))

(defun %parse-int-0 (text option)
  "Python の int(s, 0) 相当。0x / 0o / 0b 接頭辞と 10 進を受ける。"
  (let ((s (string-trim " " text)))
    (handler-case
        (cond
          ((and (>= (length s) 2) (string-equal "0x" s :end1 2))
           (parse-integer s :start 2 :radix 16))
          ((and (>= (length s) 2) (string-equal "0o" s :end1 2))
           (parse-integer s :start 2 :radix 8))
          ((and (>= (length s) 2) (string-equal "0b" s :end1 2))
           (parse-integer s :start 2 :radix 2))
          (t (parse-integer s :radix 10)))
      (error ()
        (error "~A の値が整数でない: ~S" option text)))))

(defun %split-option (arg)
  (let ((eq (position #\= arg)))
    (if eq
        (values (subseq arg 0 eq) (subseq arg (1+ eq)))
        (values arg nil))))

(defun %parse-arguments (argv)
  (let ((rom nil)
        (steps 4)
        (address +program-start+)
        (entry nil)
        (timer-every +instructions-per-timer+)
        (args argv))
    (loop while args
          for arg = (pop args)
          do (multiple-value-bind (name inline) (%split-option arg)
               (flet ((value ()
                        (or inline
                            (if args
                                (pop args)
                                (error "~A には値が必要" name)))))
                 (cond
                   ((string= name "--steps")
                    (setf steps (%parse-decimal (value) name)))
                   ((string= name "--address")
                    (setf address (%parse-int-0 (value) name)))
                   ((string= name "--entry")
                    (setf entry (%parse-int-0 (value) name)))
                   ((string= name "--timer-every")
                    (setf timer-every (%parse-decimal (value) name)))
                   ((and (> (length arg) 0) (char= (char arg 0) #\-))
                    (error "未知のオプション: ~A" arg))
                   (t
                    (when rom
                      (error "余分な引数: ~A" arg))
                    (setf rom arg))))))
    (list :rom rom
          :steps steps
          :address address
          :entry entry
          :timer-every timer-every)))

(defun %read-bytes-file (path)
  (with-open-file (in (pathname path) :direction :input
                      :element-type '(unsigned-byte 8))
    (let ((buffer (make-array (file-length in)
                              :element-type '(unsigned-byte 8))))
      (read-sequence buffer in)
      buffer)))

(defun %print-help ()
  "使い方を表示する。"
  (format t "usage: chip8 [-h] [--steps STEPS] [--address ADDRESS] [--entry ENTRY] [--timer-every TIMER_EVERY] [rom]~%~%CHIP-8 学習用コアをヘッドレスで数サイクル回し、画面をテキストで出す。~%~%positional arguments:~%  rom                  ROM ファイル（.ch8 など）。省略すると組み込みの顔デモを使う~%~%options:~%  -h, --help           このヘルプを表示して終了する~%  --steps STEPS        実行する命令数（既定: デモなら 4、ROM なら 200）~%  --address ADDRESS    ROM を置くアドレス（既定: 0x200）~%  --entry ENTRY        実行開始 PC。省略時は配置アドレス。roms/face.ch8 は 0x205~%  --timer-every TIMER_EVERY~%                        何命令ごとにディレイ/サウンドを 1 減らすか（既定: 11）~%")
  nil)

(defun main (&optional (argv nil argv-supplied-p))
  "コマンドラインを解析して実行し、終了コード（0 または 2）を返す。"
  (let* ((argv (if argv-supplied-p argv (uiop:command-line-arguments)))
         (help-p (or (member "-h" argv :test #'string=)
                     (member "--help" argv :test #'string=)))
         (options (unless help-p
                    (handler-case (%parse-arguments argv)
                      (error (e)
                        (format *error-output* "chip8: ~A~%" e)
                        (return-from main 2))))))
    (when help-p
      (%print-help)
      (return-from main 0))
    (let ((rom         (getf options :rom))
          (steps       (getf options :steps))
          (address     (getf options :address))
          (entry       (getf options :entry))
          (timer-every (getf options :timer-every))
          (machine     (make-instance 'chip8))
          (label       nil))
      (if (null rom)
          (progn
            (load-face machine)
            (setf label "組み込み顔デモ"))
          (let ((data (%read-bytes-file rom)))
            (load-program machine data address)
            (cond
              (entry
               (setf (chip8-pc machine) entry))
              ((and (equalp data (face-rom))
                    (= address +program-start+))
               (setf (chip8-pc machine) +face-entry+)))
            (when (and (not (member "--steps" argv :test #'string=))
                       (not (equalp data (face-rom))))
              (setf steps 200))
            (setf label rom)))
      (let ((entry-pc (chip8-pc machine))
            (executed 0)
            (stopped nil))
        (loop for n from 0 below steps
              do (handler-case (cycle machine)
                   (unknown-opcode (condition)
                     (setf stopped condition)
                     (return)))
                 (incf executed)
                 (when (and (> timer-every 0)
                            (zerop (mod executed timer-every)))
                   (tick-timers machine)))
        (format t "# ~A~%" label)
        (format t "# 実行命令数: ~D  PC=0x~4,'0X  I=0x~3,'0X~%"
                executed (chip8-pc machine) (chip8-i machine))
        (format t "# V1=~2,'0X V2=~2,'0X VF=~D~%"
                (aref (chip8-v machine) 1)
                (aref (chip8-v machine) 2)
                (aref (chip8-v machine) #xF))
        (when (= entry-pc +code-address+)
          (format t "# 命令開始: 0x~3,'0X~%" +code-address+))
        (when stopped
          (format t "# 停止: ~A~%" stopped))
        (format t "~A~%" (render-text machine))
        (if stopped 2 0)))))
