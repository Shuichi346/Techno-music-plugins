# Acid Circuit

Apple SiliconのMacで動く、アシッドテクノ制作向けVST3インストゥルメントです。macOS 26以降のVST3対応DAWで使用します。1台でベース、ドラム、サンプルを打ち込み、曲順を組んでステレオWAVに書き出せます。

## 最初の1曲を鳴らす

1. `AcidCircuit.vst3` を `~/Library/Audio/Plug-Ins/VST3/` に置きます。インストール済みならこの手順は不要です。
2. DAWのプラグイン一覧を更新し、インストゥルメントトラックに **Acid Circuit** を挿します。
3. **SONG** のまま、DAWを138 BPM、4/4拍子にして先頭から再生します。MIDIクリップは不要です。初期曲はAマイナーの112小節です。
4. **CUTOFF** をゆっくり上げ、**RESO** で響きを強めます。**MOTION** は8小節周期でフィルターを動かします。手動で動かしたいときは0にします。
5. **EXPORT WAV** を押すと、曲全体を48 kHz、24 bit、ステレオで保存します。初期曲は3秒の余韻を含めて約3分18秒です。

DAWを止めている間は **PREVIEW** で先頭から試聴できます。停止時にプラグインの処理を休止するDAWでは、DAW側の再生を使ってください。DAW再生中はホストが通知するテンポと位置に同期します。曲の先頭はDAWのプロジェクト先頭です。

## パターンと曲順

| 操作 | 動作 |
| --- | --- |
| LOOP | 選択した1小節を繰り返します。A〜Hの8パターンを個別に編集できます。 |
| SONG | 画面下の16区間を左から順に1回再生します。各区間をクリックしてパターンと小節数を指定します。1・2・4・8・16小節、またはSkipを選べます。 |
| FOLLOW | 再生中のパターンを自動表示します。A〜Hをクリックすると自動追従が解除され、再生を続けながら別のパターンを編集できます。 |
| NEW BASS | ドラムとサンプルを残し、Aマイナーのベースを生成します。 |
| COPY / PASTE / CLEAR | 表示中のパターン全体をコピー、貼り付け、消去します。DRUMSとPERCの両方が対象です。 |
| UNDO | 直前のシーケンス編集を1回取り消します。ノブ操作と音声ファイルの読み込みは対象外です。 |

同じパターンを使っている区間には同じ編集が反映されます。特定の区間だけ変えるときは、コピーを別のバンクに貼り付けてから曲順を変更します。DAWのプロジェクトには各パターン、曲順、音色の設定、読み込んだサンプルの音声データを保存します。

## 音作り

- **BASS SYNTH** は[TB-303の操作系](https://cdn.roland.com/assets/media/pdf/TB-303_OM.pdf#page=34)を参考にしたモノフォニックシンセです。SAWとSQRで鋸歯状波と矩形波を切り替えます。2倍のサンプリング周波数で発振、ダイオードラダー型フィルター、歪みを処理します。BASSのマスをクリックして発音と休符を切り替え、上下にドラッグして半音単位で音程を変えます。ACCENTは強調、SLIDEは次の音への滑らかな移行です。
- **DRUM MACHINE** は[TR-808の16音色](https://support.roland.com/hc/en-us/articles/201963539-TR-808-Technical-Specifications)を参考に、発振器、ノイズ、フィルター、減衰で合成します。DRUMSとPERCで8音ずつ表示します。両ページは同時に鳴ります。ドラム名をクリックして試聴し、上下にドラッグして音量を調整します。Mは全パターン共通のミュートです。TUNEとDECAYはキック、SNAPはスネア、HATSはハイハットとシンバルの長さを調整します。
- **SAMPLER** はステレオのワンショット1音を再生します。LOADでWAVまたはAIFFを読み込みます。モノ／ステレオ、8〜384 kHz、最大1,440,000フレームです。48 kHzなら30秒です。STARTは再生方向の先頭からの位置、PITCHは±24半音、DECAYは減衰、REVERSEは逆再生です。波形をクリックして試聴し、Optionクリックで内蔵音のOrbit Amに戻します。
- **MIX / FX** でスウィング、フィルターの自動変化、付点8分のステレオディレイ、出力音量を調整します。キックに合わせてベースとサンプルが少し下がります。ECHOはディレイの音量、FDBKは繰り返しの強さです。

各ステップは16分音符です。ドラムとサンプルは横ドラッグで連続入力できます。Shiftクリックか右クリックで強い打音にします。横棒が付いたマスが強い打音です。ノブとプレビュー用BPMは上下ドラッグで調整、Shiftで微調整、ダブルクリックで初期値に戻せます。

音色は独自の近似モデルです。実機の録音やメーカーのプリセットは使用していません。実機との波形一致を保証するものではありません。

## MIDIと書き出し

**MIDI** は内蔵シーケンサーを止めて外部演奏を受けます。チャンネル10以外はベースです。音を重ねるとスライドし、高いベロシティでアクセントが付きます。チャンネル10の割り当ては次の通りです。

| 音色 | ノート番号 | 音色 | ノート番号 |
| --- | ---: | --- | ---: |
| キック | 36 | ミッドタム | 47 |
| スネア | 38 | ハイタム | 50 |
| クラップ | 39 | ローコンガ | 64 |
| クローズドハット | 42 | ミッドコンガ | 63 |
| オープンハット | 46 | ハイコンガ | 62 |
| ロータム | 41 | クラベス | 75 |
| リム | 37 | マラカス | 70 |
| カウベル | 56 | シンバル | 49 |
| サンプル | 60 | | |

**EXPORT WAV** は、現在の設定、ミュート、プレビュー用BPMを使ってSONG全体をレンダリングします。DAW側のテンポ変化、外部MIDI演奏、オートメーション、後段のエフェクトを含める場合は、DAWの書き出し機能を使います。プラグインの音声出力は32 bit浮動小数点ステレオ1系統です。

## ビルドと確認

Xcodeのコマンドラインツール、CMake 3.28以降、Ninja、Gitを使用します。リポジトリ直下で実行します。初回はCMakeが[Steinberg VST3 SDK 3.8.0 build 66](https://github.com/steinbergmedia/vst3sdk/tree/v3.8.0_build_66)と必要なサブモジュールを取得します。

```sh
cmake -S AcidCircuit -B build/release -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_OSX_ARCHITECTURES=arm64
cmake --build build/release --parallel 6
ctest --test-dir build/release --output-on-failure
```

出力は `build/release/AcidCircuit.vst3` です。ビルド操作だけではインストール先を変更しません。テストは署名、Steinberg Validator、音源とWAVの入出力、実際のVST3を読み込むテスト用ホストでの操作と状態復元を確認します。画面の確認用に `build/release/Editor.png` を作成します。

## ライセンスと配布

ソースコードは[MITライセンス](LICENSE)です。[VST3 SDKは3.8からMITライセンス](https://steinbergmedia.github.io/vst3_dev_portal/pages/VST%2B3%2BLicensing/Index.html)です。ビルド時に本体とSDKのライセンスをバンドルの `Contents/Resources` に同梱します。バイナリを配布する際も両方の表示を残してください。追加で読み込む音源の利用条件は各音源の提供元に従ってください。

ビルドでは[AppleのAd-hoc署名](https://developer.apple.com/documentation/security/seccodesignatureflags/adhoc?language=objc)を使用します。Developer ID署名と[Appleの公証](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)は行っていません。インターネット経由で配布したバイナリは、受け取り側のMacで読み込みが制限されることがあります。
