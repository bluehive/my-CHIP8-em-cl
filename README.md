# my-CHIP8-em-cl

Common Lisp で CHIP-8 エミュレータを学ぶためのリポジトリです。
[bluehive/my-CHIP8-em](https://github.com/bluehive/my-CHIP8-em)（Python 版）の Common Lisp 移植です。

- 言語: Common Lisp（SBCL + ASDF）
- 依存パッケージ: なし
- ライセンス: [BSD-2-Clause](LICENSE)
- 画面と入力の確認はヘッドレスです。ウィンドウは置きません。

## 仕様とコードの対応

命令の意味の正本は [docs/CHIP-8-命令セット.md](docs/CHIP-8-命令セット.md) です。
状態の切り方と描画の手順は [docs/chip8-part1-仕様.md](docs/chip8-part1-仕様.md) です。
コードは `src/chip8/machine.lisp` の `chip8` クラスに、メモリ・画面・レジスタ・キーをまとめて置きます。

いま実行するのは Part 1 の命令に、キー状態を見る 2 命令を足したものです。

| オペコード | 意味 |
|---|---|
| `00E0` `00EE` | 画面消去、サブルーチンから戻る |
| `1NNN` `2NNN` | ジャンプ、呼び出し |
| `3XNN` `4XNN` | 即値と比較してスキップ |
| `6XNN` `7XNN` | 即値の格納、加算（キャリーは立てない） |
| `ANNN` `DXYN` | I の設定、スプライト描画 |
| `EX9E` `EXA1` | キーが押されている / いないならスキップ |

表に無い命令は `unknown-opcode` 条件で止まります。`0NNN`（RCA 1802 の呼び出し）は実装しません。
シフトと `FX55` / `FX65` は未実装です。文書の正本は COSMAC 側（`VY` をシフトして `VX` へ、`I` は増やす）ですが、分岐はまだありません。

マイクロスタックマシンは CHIP-8 とは別の教材です。命令もメモリも共用しません。

- 短い正本: [docs/stack-machine-仕様.md](docs/stack-machine-仕様.md)
- 厚い説明: [docs/wiki/Home.md](docs/wiki/Home.md)（docs/wiki/ ミラー）

## 起動

SBCL と ASDF（SBCL に同梱）があれば動きます。依存パッケージはありません。

```bash
sbcl --script run.lisp
```

引数なしは組み込みの顔デモです。4 命令のあと、64×32 のテキスト画面に 8×5 の顔が出ます。

```text
        ████
        █  █
        ████
        █  █
        ████
```

同梱 ROM は自作の `roms/face.ch8` だけです。先頭 5 バイトはスプライトなので、PC は `0x205` から始まります。
`sbcl --script run.lisp roms/face.ch8` はこのファイルだと入口を自動で合わせます。

他の `.ch8` は、プログラムが `0x200` から始まるものとして読みます。

```bash
sbcl --script run.lisp path/to/game.ch8 --steps 200
sbcl --script run.lisp path/to/game.ch8 --address 0x200 --entry 0x200 --steps 50
```

このコアが知らない命令に当たると、そこまでの画面を出して終了コード 2 で止まります。有名 ROM の多くは未実装命令を使うので、顔は出ません。それは未実装の検出です。

キーは対話では取りません。`(set-key machine #xA t)` で状態を置いてから `EX9E` / `EXA1` を実行します。

タイマは命令サイクルでは減らしません。CLI は既定で 11 命令ごとに `tick-timers` を 1 回呼びます（目安: 約 700 命令/秒に対して 60Hz）。`FX07` などはまだ無いので、減算の結果はログに出ません。

## テスト

```bash
sbcl --script run-tests.lisp
```

第一号は「顔スプライトの指定画素が点灯している」です。衝突で `VF=1` になること、画面端でクリップすること、未知命令で止まることも見ます。

## ライセンス

- 本リポジトリ: BSD-2-Clause。原著 `bluehive/my-CHIP8-em`（Copyright (c) 2026, 蒼蜂）の Common Lisp 移植です。
- [docs/CHIP-8-命令セット.md](docs/CHIP-8-命令セット.md) は mattmikolay 氏の CHIP-8 命令セット解説の日本語訳で、CC BY-SA 4.0 の下でライセンスされています。原文の注記と出典をそのまま残しています。
