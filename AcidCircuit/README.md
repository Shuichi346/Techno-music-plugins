# Acid Circuit

単体版とVST® 3版の使い方は、各言語の操作ガイドをご覧ください。ビルドとインストールの手順はリポジトリ直下のREADMEにあります。

For instructions on playing, editing and saving songs, see the user guide. The repository README covers building and installation.

| 言語 / Language | 操作ガイド / User guide | MCP | ビルド / Build |
| --- | --- | --- | --- |
| 日本語 | [操作ガイド](docs/USER_GUIDE_ja.md) | [AIで作曲する](docs/USER_GUIDE_ja.md#aiで作曲する) | [ビルドとインストール](../README_ja.md#ビルドとインストール) |
| English | [User guide](docs/USER_GUIDE.md) | [Compose with AI](docs/USER_GUIDE.md#compose-with-ai) | [Build and install](../README.md#build-and-install) |

## ビルドと確認 / Build and verification

初回はCMakeが[Steinberg VST3 SDK 3.8.0 build 66](https://github.com/steinbergmedia/vst3sdk/tree/v3.8.0_build_66)と必要なサブモジュールを取得します。

出力は `build/release/AcidCircuit.app` と `build/release/AcidCircuit.vst3` です。自動インストールは行いません。テストでは署名、音源とWAVの入出力、単体版の再生と曲の復元、MIDI入力、Steinberg Validator、テスト用ホストでのVST3の操作と状態復元を確認します。単体版ではMCP経由のファイル操作と共有中の曲の編集も検証します。VST3の画面は `build/release/Editor.png` に出力します。

On the first build, CMake fetches Steinberg VST3 SDK 3.8.0 build 66 and the required submodules. The full build creates `AcidCircuit.app` and `AcidCircuit.vst3` in `build/release/` without installing them.

The tests cover signatures, synthesis, WAV input and output, standalone playback and recall, MIDI input, Steinberg Validator and VST3 editing and recall in a test host. The standalone tests also exercise MCP file operations and live edits in a shared window. The host saves an editor screenshot to `build/release/Editor.png`.

## ライセンスと配布 / Licensing and distribution

ソースコードは[MITライセンス](LICENSE)です。[VST3 SDKは3.8からMITライセンス](https://steinbergmedia.github.io/vst3_dev_portal/pages/VST%2B3%2BLicensing/Index.html)です。ビルド時に本体とSDKのライセンスをバンドルの `Contents/Resources` に同梱します。バイナリを配布する際も両方の表示を残してください。追加で読み込む音源の利用条件は各音源の提供元に従ってください。

ビルドでは[AppleのAd-hoc署名](https://developer.apple.com/documentation/security/seccodesignatureflags/adhoc?language=objc)を使用します。Developer ID署名と[Appleの公証](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)は行っていません。インターネット経由で配布したバイナリは、受け取り側のMacで読み込みが制限されることがあります。

Acid Circuit and the bundled VST3 SDK use the MIT license. Keep both notices in `Contents/Resources` when distributing either bundle. Check the terms for any samples you import.

The build uses ad-hoc signing without Developer ID signing or Apple notarization. macOS may restrict opening downloaded copies.

## 商標について / Trademarks

VSTはSteinberg Media Technologies GmbHの登録商標です。

VST is a registered trademark of Steinberg Media Technologies GmbH.
