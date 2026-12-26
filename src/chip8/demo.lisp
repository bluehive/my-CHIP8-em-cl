;;;; 組み込みデモ。外部 ROM を同梱しない。
;;;;
;;;; レイアウトは Part 1 のテストと同じ考え方である。
;;;; スプライトを 0x200、命令をその直後に置き、PC は命令の先頭から始める。
;;;;
;;;; 描くのは 8×5 の顔である。
;;;;   █ █ █ █
;;;;   █     █
;;;;   █ █ █ █
;;;;   █     █
;;;;   █ █ █ █

(in-package #:chip8)

(defparameter *face*
  (coerce '(#xF0 #x90 #xF0 #x90 #xF0)
          '(simple-array (unsigned-byte 8) (*)))
  "5 バイト。各バイトの上位 4 ビットだけが点灯する。")

(defparameter *face-program*
  (coerce '(#x61 #x08  ; LD V1, 8
            #x62 #x04  ; LD V2, 4
            #xA2 #x00  ; LD I, 0x200（LOAD-FACE がスプライトをここへ置く）
            #xD1 #x25) ; DRW V1, V2, 5
          '(simple-array (unsigned-byte 8) (*)))
  "6XNN / ANNN / DXYN。X=1 に列 8、Y=2 に行 4。I はスプライト先頭。")

(defconstant +sprite-address+ +program-start+)
(defconstant +code-address+ (+ +program-start+ 5)) ; 0x205
(defconstant +face-entry+ +code-address+)

(defun face-rom ()
  "0x200 から連続したバイト列。CLI がファイルとしても読める。"
  (concatenate '(simple-array (unsigned-byte 8) (*))
               *face* *face-program*))

(defun load-face (machine)
  "スプライトと命令を置き、PC を命令の先頭にする。"
  (load-program machine (face-rom) +sprite-address+)
  (setf (chip8-pc machine) +code-address+)
  machine)
