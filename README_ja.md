<table>
  <thead>
    <tr>
      <th style="text-align:center"><a href="README_ja.md">日本語</a></th>
      <th style="text-align:center"><a href="README.md">English</a></th>
    </tr>
  </thead>
</table>

# Acid Circuit

Acid Circuitは、Apple Silicon搭載のMacでアシッドテクノを作るための音源です。**単体アプリ**と**VST® 3プラグイン**で同じC++音源と編集画面を使えます。TB-303を参考にしたベースシンセ、TR-808系のドラム16音色、ワンショットサンプルを打ち込めます。16ステップのパターンを8個まで使い、曲を最大16区間に分けてステレオWAVに書き出せます。

**使い方は[日本語の操作ガイド](AcidCircuit/docs/USER_GUIDE_ja.md)をご覧ください。** 初期曲の再生から、8小節の曲作り、プロジェクトの保存、WAV書き出しまでを順に説明しています。

単体版に内蔵したMCPサーバーを使って、[Codexにテクノの制作を頼む](#codexで作曲する)こともできます。

**[「Alloy 138」を試聴する（MP3・約35秒・817 KiB）](githubreadme/alloy-138.mp3?raw=true)**

SoundCraftでAcid Circuitを1台だけ使って制作した、138 BPM・全80小節の曲から、21〜40小節目を抜き出しました。**0:10** ごろにキックが抜け、金属音のサンプルとディレイが前に出ます。**0:21** から、下の画面のパターンGで四つ打ちに戻ります。

<a href="githubreadme/acid-circuit-pattern-g.jpg"><img src="githubreadme/acid-circuit-pattern-g.jpg" alt="SoundCraftで開いたAcid Circuit。パターンGのベースのスライド、ドラム、Alloy-Aの波形と全80小節の曲順" width="480"></a>

*VST3版で開いた「Alloy 138」のパターンG。画像をクリックすると原寸で確認できます。*

## ビルドとインストール

**macOS 26以降**のApple Silicon搭載Mac、Xcodeコマンドラインツール、CMake 3.28以降、Ninja、Gitが必要です。初回は単体版だけをビルドする場合も、Steinberg VST3 SDK 3.8.0 build 66をダウンロードします。

リポジトリ直下で次のコマンドを実行すると、両方をビルドしてテストします。

```sh
./script/build.sh
```

| 形式 | 個別にビルド・テストする場合 | 出力先とインストール方法 |
| --- | --- | --- |
| 単体アプリ | `./script/build.sh app` | `build/release/AcidCircuit.app` をそのまま開けます。DAWは不要です。 |
| VST3プラグイン | `./script/build.sh vst3` | `build/release/AcidCircuit.vst3` を `~/Library/Audio/Plug-Ins/VST3/` にコピーし、DAWでプラグイン一覧を更新します。 |

単体版のビルド、テスト、起動を一度に行うには `./script/build_and_run.sh` を実行します。ビルド時にアドホック署名と署名の検証を行います。自動インストールとAppleの公証は行いません。

## Codexで作曲する

1. `./script/build.sh app` または上記の一括ビルドで単体版を作ります。
2. Codexでリポジトリ直下を信頼済みのプロジェクトとして開き、新しいチャットを開始します。`/mcp` で[プロジェクト専用の設定](.codex/config.toml)に登録した `acid_circuit` を確認します。
3. 次のように依頼します。アプリを閉じたままでも新曲を作れます。

> Acid Circuitで136 BPMのアシッドテクノを16小節作って。9〜12小節はキックを抜いて、最後の4小節は四つ打ちに戻して。曲とWAVを「Night Loop」で保存して、アプリで開いて。

保存先は `~/Music/Acid Circuit/` です。既存ファイルは上書きしないので、別案には新しい名前を付けます。[開いている曲を編集する](AcidCircuit/docs/USER_GUIDE_ja.md#開いている曲を一緒に編集する)場合は **File → Allow MCP Control** をオンにし、**Copy MCP ID** でコピーしたIDを信頼できるローカルのAIにだけ伝えます。共有をオフにするか、ウインドウを閉じるとIDは無効になります。

[ほかのAIエージェント](AcidCircuit/docs/USER_GUIDE_ja.md#ほかのaiエージェントと接続する)には、MCP **2026-07-28** のstdio対応が必要です。MCPは単体版専用です。

## 保存した音色の復元

- **単体版** — [「Alloy 138」での検証](NOTES.md#standalone-project-recall)では、曲を開き直して再生しても、SONGとLOOPの両方で全24項目の設定が維持されました。書き出したWAVも元のWAVとバイト単位で一致しました。
- **SoundCraft 0.21.0でのVST3版** — セッションを開き直し、[DAWで再生を始めると12項目が初期値に戻る問題](NOTES.md#soundcraft-0210-session-recall)が未解決です。セッションを閉じる前に、意図した音のWAVを残すことをおすすめします。他のDAWでの再現は未確認です。

[変更履歴](CHANGELOG.md)と[今後の改善候補](NOTES.md#improvement-priorities)は英語でまとめています。

## ライセンス

ソースコードは[MITライセンス](AcidCircuit/LICENSE)です。バイナリの再配布時には、`Contents/Resources` 内のAcid CircuitとSteinberg SDKの両方のライセンス表示を残してください。

## 商標について

VSTはSteinberg Media Technologies GmbHの登録商標です。

VST is a registered trademark of Steinberg Media Technologies GmbH.
