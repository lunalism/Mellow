<p align="center"><a href="README.md">English</a> · <a href="README.ko.md">한국어</a> · <b>日本語</b></p>

<p align="center"><img src="docs/readme-assets/app-icon.png" width="112" alt="Mellow"></p>

<h1 align="center">Mellow</h1>

<p align="center"><b><i>Little moments, lasting memories.</i></b></p>

<p align="center">小さな瞬間を、ずっと残る思い出に。</p>

<p align="center"><img src="docs/readme-assets/hero.jpg" width="100%" alt="Mellowで作ったVlogの3つの場面。海沿いの道、路面電車から見た街、青空の下の鉄道信号"></p>

Mellowは、日常の瞬間から短いVlogを作るiPhoneアプリです。

数秒ずつ撮ったクリップをつなぎ、字幕と音楽を添えて、一日をひとつの動画に残せます。

<p align="center"><a href="https://apps.apple.com/app/id6851109478"><img src="docs/readme-assets/app-store-badge-ja.svg" height="48" alt="App Storeからダウンロード"></a></p>

<p align="center"><sub>バージョン1.0 · 2026年12月25日リリース · iPhone、iOS 18.0以降</sub></p>

## 小さなかけらで残す一日

特別な一日でなくても、大丈夫。
何気ない日常も、いつか大切な思い出になるから。

Mellowは、あえて小さく作っています。
開くとすぐにカメラが表示され、1回に最大5秒ほどのクリップを撮影し、編集は短いVlogに必要なものだけに絞りました。
プロ向けの動画編集アプリではなく、それを目指してもいません。

<!-- Reserved: screenshots/ja/06-export.png replaces trim.png once a final export-result capture is available. -->
<table>
  <tr>
    <td align="center" width="33%" valign="top">
      <img src="docs/readme-assets/screenshots/ja/01-capture.png" width="240" alt="撮影"><br>
      <b>撮影</b><br>
      <sub>ワンタップで瞬間を残す。</sub>
    </td>
    <td align="center" width="33%" valign="top">
      <img src="docs/readme-assets/screenshots/ja/02-edit.png" width="240" alt="編集"><br>
      <b>編集</b><br>
      <sub>クリップをひとつの画面で整える。</sub>
    </td>
    <td align="center" width="33%" valign="top">
      <img src="docs/readme-assets/screenshots/ja/trim.png" width="240" alt="長さ調整"><br>
      <b>長さ調整</b><br>
      <sub>好きなところだけを残す。</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="33%" valign="top">
      <img src="docs/readme-assets/screenshots/ja/03-caption.png" width="240" alt="字幕"><br>
      <b>字幕</b><br>
      <sub>場所や時間、思いを添える。</sub>
    </td>
    <td align="center" width="33%" valign="top">
      <img src="docs/readme-assets/screenshots/ja/04-music.png" width="240" alt="サウンド"><br>
      <b>サウンド</b><br>
      <sub>音楽と元の音のバランスを整える。</sub>
    </td>
    <td align="center" width="33%" valign="top">
      <img src="docs/readme-assets/screenshots/ja/05-preview.png" width="240" alt="確認と保存"><br>
      <b>確認と保存</b><br>
      <sub>最後まで見て、保存や共有。</sub>
    </td>
  </tr>
</table>

## できること

- **撮影**: 背面・前面カメラで1、2、3、4、5秒から選んで撮影でき、途中で止めることもできます。
- **読み込み**: 写真アプリの縦向きQuickTime動画（H.264、HEVC）を読み込み、長い動画は1〜5秒の範囲を選べます。
- **編集**: クリップの長さ、構図、順番の変更や削除ができ、取り消しとやり直しにも対応しています。
- **字幕**: 5種類の書体から選び、サイズ、色、縁取り、不透明度、位置を調整できます。
- **サウンド**: クリップごとに元の音の大きさを決め、内蔵の10曲から1曲を自動フェード付きで加えられます。
- **保存と共有**: 完成した動画を写真アプリに保存したり、iOSの共有シートで送ったりできます。

Mellow 1.0は縦向き9:16の動画を作成し、最新のプロジェクトを1つ保存します。

## プライバシーはiPhoneの中に

アカウントも、広告も、利用状況の分析もありません。
撮影、編集、書き出しはすべてiPhone上で行われ、写真アプリの元の動画を変更したり削除したりすることはありません。
Mellowが動画をサーバーにアップロードすることはなく、共有は自分で選んだときだけ行われます。

## 動作環境

| | |
|---|---|
| **デバイス** | iPhone |
| **システム** | iOS 18.0以降 |
| **品質の基準** | iPhone 12で検証 |
| **言語** | 英語、韓国語、日本語（iOSの設定に従います） |
| **現在のバージョン** | 1.0（ビルド2） |

## 動画の書き出し

| | |
|---|---|
| **解像度** | 1080 × 1920（9:16） |
| **フレームレート** | 30 fps |
| **ビデオ** | H.264 High Profile、SDR（BT.709）、目標平均12 Mbps |
| **オーディオ** | AAC-LC、48 kHzステレオ、192 kbps |
| **ファイル** | MP4 |

## 使用技術

MellowはSwiftとAppleのフレームワークだけで作られており、サードパーティのSDKやパッケージは使っていません。

| | |
|---|---|
| **画面** | SwiftUI、Observation、UIKit |
| **カメラとメディア** | AVFoundation、Core Media、Core Image、Media Toolbox、Accelerate |
| **文字とモーション** | Core Text、Core Motion |
| **保存と写真ライブラリ** | SwiftData、PhotosUI、Photos |

## ソースからのビルド

Xcodeで`Mellow.xcodeproj`を開き、`Mellow`スキームを実行します。

App Store版に入っている10曲の音楽は、このリポジトリには**含まれていません**。
そのため、新しくクローンした環境ではリリース版と動作が異なります。

- **Debug** ビルドでは警告が表示され、音楽は利用できない状態になります。
- **Release** ビルドは正確な音楽ファイルを検証するため、エラーで停止します。

カメラを使うには実機のiPhoneが必要です。
プロジェクトの文書は[`docs/`](docs/)にあり、主に韓国語で書かれています。

## サポート

[サポートページ](https://lunalism.github.io/Mellow/support/) · [プライバシーポリシー](https://lunalism.github.io/Mellow/privacy/)

## ライセンスと注意事項

- このリポジトリ全体に適用するライセンスはまだ決まっておらず、この文書のいかなる内容もライセンスを付与するものではありません。
- [`MellowApp/Resources/CaptionFonts/`](MellowApp/Resources/CaptionFonts/)の字幕用フォントは、SIL Open Font License 1.1に基づく第三者の著作物で、書体ごとに`OFL.txt`が付属しています。
- 内蔵の音楽は、このリポジトリを通じて配布またはライセンスされるものではありません。
- Apple、Appleロゴ、iPhone、App Storeは、Apple Inc.の商標です。
