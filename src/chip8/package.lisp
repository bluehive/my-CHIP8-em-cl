;;;; chip8 パッケージ定義

(defpackage #:chip8
  (:use #:cl)
  (:export
   ;; 定数
   #:+display-width+
   #:+display-height+
   #:+memory-size+
   #:+program-start+
   #:+stack-depth+
   #:+register-count+
   #:+font-size+
   #:*font*
   ;; 条件
   #:unknown-opcode
   #:unknown-opcode-opcode
   #:unknown-opcode-pc
   ;; 機械
   #:chip8
   #:reset
   #:load-program
   #:set-key
   #:pixel
   #:lit-pixels
   #:render-text
   #:tick-timers
   #:cycle
   #:run
   #:chip8-memory
   #:chip8-display
   #:chip8-v
   #:chip8-i
   #:chip8-pc
   #:chip8-stack
   #:chip8-sp
   #:chip8-delay
   #:chip8-sound
   #:chip8-keys
   #:chip8-halted
   #:chip8-last-opcode
   ;; デモ
   #:*face*
   #:*face-program*
   #:+sprite-address+
   #:+code-address+
   #:+face-entry+
   #:face-rom
   #:load-face
   ;; CLI
   #:*instructions-per-timer*
   #:main))
