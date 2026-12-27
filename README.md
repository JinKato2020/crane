# クレーン試験対策アプリ (CraneExam)

クレーン・デリック運転士試験の学習用 iOS アプリ（SwiftUI）。

## v1 の機能
- 5タブ構成：**ホーム / 学科 / 成績 / マイノート / 設定**
- **学科**にオリジナル模擬試験 **全8回（各40問・計320問）** を収録。解答・採点・解説表示。
- 結果は端末内に保存し、**成績**で得点・分野別正答率・弱点分析を表示。
- 間違えた問題・ブックマークを**マイノート**に自動集約。
- ダークテーマ（ゴールドアクセント）。ホームにヒーロー画像。

## 技術構成
- SwiftUI / iOS 16+
- Xcode プロジェクトは **XcodeGen**（`project.yml`）から生成（`.xcodeproj` はコミットしない）
- **GitHub Actions（macOS ランナー）** で自動ビルド → **TestFlight 内部テスト**へアップロード

## 問題データ
- [章別問題の追加・OTA配信手順](docs/chapter-practice-ota.md)
- 模試は全8回320問、章ごとの問題は各章250問（全1,000問）です。模試の問題は**すべてオリジナルの作問**です。[章・節別の問題数と配分根拠](docs/chapter-practice-allocation-1000.md)
- 市販教科書の全文テキスト等の著作物はこのリポジトリに**含めていません**。

---

## セットアップ（CIで TestFlight へ出すまで）

### 前提
1. Apple Developer Program 加入済み。
2. App Store Connect に本アプリの枠を作成済み（**Bundle ID を `com.safa.crane` に合わせる**。別IDにする場合は `project.yml` と ASC を一致させる）。
3. App Store Connect API キー（**App Manager** 以上）を発行し、`.p8` ファイルを取得。

### GitHub Secrets（リポジトリ Settings → Secrets and variables → Actions）
| Secret 名 | 内容 |
|-----------|------|
| `DEVELOPMENT_TEAM` | Apple Developer の Team ID（10桁。例 `A1B2C3D4E5`） |
| `ASC_KEY_ID` | App Store Connect API キーの Key ID |
| `ASC_ISSUER_ID` | API キーの Issuer ID（UUID） |
| `ASC_KEY_P8_BASE64` | `.p8` ファイルを base64 化した文字列 |

`.p8` の base64 化：
```bash
# macOS / Linux
base64 -i AuthKey_XXXXXX.p8 | tr -d '\n'
# Windows (PowerShell)
[Convert]::ToBase64String([IO.File]::ReadAllBytes("AuthKey_XXXXXX.p8"))
```
出力文字列を `ASC_KEY_P8_BASE64` に貼り付け。

### ビルドの実行

GitHub Actions の **iOS Build & TestFlight** を手動実行するか、main にビルド対象の変更を push します。通常は1回の実行で TestFlight と公開用の両方を準備します。

| 用途 | 手動実行の testflight_ota | main のコミット | IPA |
|---|---|---|---|
| TestFlight と App Store 共通 | OFF（既定） | 専用指定なし | testflight-appstore |
| 開発中の教材を内部テスト | ON | [TestFlight OTA] を含む | internal-only（公開不可） |

共通版は公開用の同梱データを使用します。起動後の更新には本番教材を使用し、開発教材の切り替え機能は組み込みません。ビルド自体はどちらの OTA 配信も実行しません。

Release を一度だけ署名・書き出しし、配布設定、アプリ ID、表示版、ビルド番号を確認します。GitHub Actions に IPA を保存した後、同じファイルの SHA-256 を再確認して App Store Connect に1回送信します。保存に失敗した場合やファイルの変更を検出した場合は送信しません。実行サマリーに表示される値は展開した IPA の SHA-256 です。

公開時には App Store Connect でテスト済みの同じバージョンとビルド番号を選びます。再ビルドや再アップロードは不要です。審査提出・一般公開は別操作です。

### TestFlight専用教材

- 内部テスト用ビルドは手動実行で `testflight_ota` をオンにするか、ビルド対象の main への最新コミットの件名に `[TestFlight OTA]` を入れる。内部テスト用は App Store へ提出しない。
- 初回は開発中の教材を選択。「設定」→「データ」で本番教材と比較できる。切り替えが失敗した場合は現在の教材を保持する。解答履歴とブックマークは共通。
- 教材の更新は「TestFlight 専用教材配信」を手動実行。ローカルでは `python tools/publish_testflight.py --publish --verify`。配信対象は `crane-testflight/` のみ。URLで取得可能なので非公開情報は含めない。通常の配信操作は本番利用者に届く。
- 表示版は 1.1.1 から 1.1.2、1.1.3 とビルドごとに進む。実行前の `python tools/build_version.py` で次の番号を表示。新しいビルドでは GitHub の `ios/vX.Y.Z` タグで番号を予約する。手動実行では `version` にこの番号を記入すると実行名にも表示される。実際の版はジョブ名、サマリー、アップロード後のタグとリリースに記録。ビルドの状態照会、監視、完了待ちは行わない。

---

## ローカル開発（Mac が必要）
```bash
brew install xcodegen
xcodegen generate      # CraneExam.xcodeproj を生成
open CraneExam.xcodeproj
```

## ディレクトリ
```
crane-app/
├─ project.yml                  # XcodeGen 定義
├─ .github/workflows/ios.yml    # CI（ビルド→TestFlight）
└─ CraneExam/
   ├─ CraneExamApp.swift        # エントリ
   ├─ Theme.swift / Router.swift / Models.swift / Store.swift / Components.swift
   ├─ Views/                    # Home / Study / Quiz / Result / Score / Note / Settings
   ├─ Resources/exams.json      # 模試8回=320問（オリジナル）
   ├─ Resources/retired_exams.json  # 移動前の成績・誤答・ブックマーク参照用
   └─ Assets.xcassets/          # AppIcon / AccentColor / Hero
```
