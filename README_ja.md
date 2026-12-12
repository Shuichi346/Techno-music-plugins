<table>
  <thead>
    <tr>
      <th style="text-align:center"><a href="README_ja.md">日本語</a></th>
      <th style="text-align:center"><a href="README.md">English</a></th>
    </tr>
  </thead>
</table>

# Acid Circuit

Apple Silicon搭載のMacでアシッドテクノを作るためのVST3音源です。TB-303を参考にしたベースシンセ、TR-808系のドラム16音色、ワンショットサンプルを同じ画面で打ち込めます。パターンを並べて曲を組み立て、ステレオWAVに書き出せます。

**[「Alloy 138」を試聴する（MP3・約35秒・817 KiB）](githubreadme/alloy-138.mp3?raw=true)**

SoundCraftでAcid Circuitを1台だけ使って制作した、138 BPM・全80小節の曲から、21〜40小節目を抜き出しました。**0:10** ごろにキックが抜け、金属音のサンプルとディレイが前に出ます。**0:21** から、下の画面のパターンGで四つ打ちに戻ります。

<a href="githubreadme/acid-circuit-pattern-g.jpg"><img src="githubreadme/acid-circuit-pattern-g.jpg" alt="SoundCraftで開いたAcid Circuit。パターンGのベースのスライド、ドラム、Alloy-Aの波形と全80小節の曲順" width="480"></a>

*「Alloy 138」のパターンG。画像をクリックすると原寸で確認できます。*

## ビルドとインストール

Apple Silicon搭載のMac、macOS 26以降、VST3対応DAW、Xcodeコマンドラインツール、CMake 3.28以降、Ninja、Gitが必要です。初回はCMakeがSteinberg VST3 SDK 3.8.0 build 66を取得します。リポジトリ直下で次のコマンドを実行します。

```sh
cmake -S AcidCircuit -B build/release -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_OSX_ARCHITECTURES=arm64
cmake --build build/release --parallel 6
ctest --test-dir build/release --output-on-failure
```

`build/release/AcidCircuit.vst3` を `~/Library/Audio/Plug-Ins/VST3/` にコピーし、DAWでプラグイン一覧を更新します。ビルドにはAd-hoc署名を使用します。Appleの公証は受けていません。

## 最初のパターンをアレンジする

1. インストゥルメントトラックに **Acid Circuit** を挿します。DAWを **138 BPM・4/4拍子** に設定し、**SONG** のまま先頭から再生します。MIDIクリップを置かずに、Aマイナーの初期曲が112小節流れます。
2. **LOOP** とパターン **A** を選び、**BASS** の音を上下にドラッグして音程を変えます。隣り合う2音のうち、手前に **SLIDE**、次に **ACCENT** を付け、**CUTOFF** をゆっくり上げて響きの変化を聴いてみてください。
3. **DRUMS** でキックとハイハットを打ち込みます。**PERC** に切り替えると残りの8音色も使えます。**LOAD** でWAVかAIFFを1音読み込み、**SAMPLE** の行をクリックして鳴らす位置を決めます。
4. **COPY** を押し、上書きしてよいパターンを選んで **PASTE** を押します。コピーを編集し、画面下の **SONG** の各区間をクリックしてパターンと小節数を指定します。16ステップのパターンを8個、曲の区間を16個まで使えます。
5. DAWを止めてプレビュー用BPMを確認します。**EXPORT WAV** はそのテンポで全曲を48 kHz・24 bitのステレオWAVに書き出します。DAWのテンポ変化やオートメーション、外部MIDI、トラックのエフェクトも含める場合はDAW側で書き出します。

音色の調整、MIDIノートの割り当て、サンプラーの仕様は[日本語の操作ガイド](AcidCircuit/README.md)にまとめています。

## SoundCraft 0.21.0での注意点

**セッションを閉じる前に、意図した音のWAVを残しておくことをおすすめします。** 今回の検証では、開き直した直後の書き出しは保存前と完全に一致しました。その後、DAWで再生を始めると、カットオフ、歪み、スウィングなど12項目が初期値に戻りました。パターン、曲順、サンプルは残りました。

SoundCraft側が古い設定値を音源に送り直している可能性があります。検証用コピーでDAW側の値を音源の保存値に合わせると、再生しても設定は維持されました。他のDAWでの再現は未確認です。停止中に **PREVIEW** が無音になる場合は、DAW側の再生を使ってください。[検証手順と根拠（英語）](NOTES.md#soundcraft-0210-session-recall)

## 今後の改善候補

1. **保存と再生の信頼性** — 別のVST3対応DAWでも開き直した後の初回再生を試し、DAWから届く設定値を確認する。音声処理が止まったときに古い同期表示やメーターが残らないようにする。
2. **曲の展開と編集** — カットオフ、歪み、ディレイの操作を区間ごとに記録し、WAVにも反映する。複数回の取り消しと、音名を直接指定できる入力方法を追加する。
3. **ミックス** — ドラム音色ごとのソロとパン、キックとベースに別々にかけられるEQ、パート別のWAV書き出しを追加する。

## ライセンス

ソースコードは[MITライセンス](AcidCircuit/LICENSE)です。バイナリの再配布時には、`Contents/Resources` 内のAcid CircuitとSteinberg SDKの両方のライセンス表示を残してください。
