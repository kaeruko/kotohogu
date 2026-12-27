# コトホグ（Kotohogu）

## Androidエミュレーターのタイムゾーンを日本にする

通常は `scripts/run_android.ps1` が自動で設定・検証するため、手動操作は不要です。タイムゾーンだけを手動で確認・変更したい場合は以下を使います。

~~~powershell
adb devices
adb shell settings put global auto_time_zone 0
adb shell cmd alarm set-timezone Asia/Tokyo
adb shell getprop persist.sys.timezone
adb shell date
~~~

`Asia/Tokyo` と `JST` または `+0900` が表示されれば設定完了です。時刻の自動同期は無効にする必要はありません。

`adb shell date` は端末に見えている日時の**確認**です（時刻そのものを変更するコマンドではありません）。複数デバイスが接続されている場合は、`adb -s デバイスID shell ...` の形式で対象を明示してください。

> 今日できたことを、まちのみんなと「ことほぐ」。

**コトホグ**は、日々のセルフケアや人とのつながり、小さな挑戦を、動物たちが暮らすまちで祝うアプリです。

筋力を使った、外へ出た、誰かと話した、好きなことを楽しんだ。そんな行動をミッションとして記録すると、住民たちが拍手をしてくれます。がんばりを数値で競うのではなく、**今日できたことを喜ぶ**ための仕組みです。

介護予防や Healthy Ageing（健康に年齢を重ねること）をテーマにしていますが、介護が必要になることや、休むことを失敗として扱いません。

## できること

- **ミッション**：デイリー7種類・ウィークリー4種類・マンスリー3種類。達成したら「できた！」で記録します。細かい運動量の入力は不要です。
- **言祝ぎ（ことほぎ）**：達成時に住民の拍手と祝福演出が表示され、1ミッションにつき10ことほぎを獲得します。獲得累計と、ガチャに使える残高は別に管理します。
- **みんなのまち**：住民がそれぞれのエリアを歩き、タップすると会話できます。累計獲得量に応じて行ける場所が増えます。
- **住民との出会い**：ことほぎを使う無料ガチャで住民を迎えられます。10回分の抽選には1回のおまけが付きます。課金ガチャではありません。
- **会話と小さな物語**：日付、ミッションの達成状況、既読のセリフ、同じ場所にいる住民などによって話が変わります。
- **履歴**：達成した日と行動をカレンダーなどで振り返れます。できなかった日への減点や連続記録の強制はありません。
- **施設**：条件を満たすと、おしゃれさんの「桜の美容室」や、とんこの薬草茶房に出会えます。

### まちのエリア

| エリア | 開放に必要な累計ことほぎ |
| --- | ---: |
| 中央ひろば | 0 |
| ふれあい公園 | 90 |
| ことほぎ商店街 | 180 |
| のんびり里 | 300 |

開放の判定には**これまでに獲得した累計**を使います。ガチャで残高を使っても、開放済みのエリアは閉じません。住民はまちへ入るたびに開放済みの行き先と出現順を抽選します。通常の同時出現上限は中央ひろば6人、公園5人、商店街5人、のんびり里4人、図書館3人です。病院・専用イベントの固定配役は維持します。

施設の開放や会話の正確な条件は [まち・住民・会話のルール](docs/town-dialogue-rules.md) にまとめています。

## 開発環境

- Flutter / Dart（CIの固定バージョン：**Flutter 3.47.6**）
- Android、iOS向けのFlutterアプリ
- Python 3（ローカルCMS、配信ツール、テスト）
- コンテンツの公開に必要な場合のみ AWS CLI v2

Flutterプロジェクトの内部名は現在も `future_lift` です（`pubspec.yaml` や一部クラス名など）。**利用者向けのアプリ名は「コトホグ」**です。READMEでは現行のアプリ名に統一しますが、互換性に関わる内部識別子はドキュメント変更だけでは改名しません。


## よく使うコマンド早見表（Windows / PowerShell）

この節は、**Androidエミュレーターで確認／CMSを編集／AABを作成／AWSへ配信**するときのコマンドを1か所にまとめたものです。詳しい仕様は後続の各節・リンク先を参照してください。いずれもリポジトリのルートから実行します。

### 共通：最新の main に更新

既に `C:\Users\mail\work\kotohogu` にチェックアウト済みの場合：

~~~powershell
cd C:\Users\mail\work\kotohogu
git switch main
git pull --ff-only origin main
flutter pub get
~~~

初回だけ、未クローンの作業フォルダで `git clone https://github.com/kaeruko/kotohogu.git` を実行してください。未コミットの変更がある場合は、上書きせず `git status` で確認してください。

### Androidエミュレーターで起動

~~~powershell
flutter emulators
flutter emulators --launch "YOUR_EMULATOR_ID"
~~~

`YOUR_EMULATOR_ID` は `flutter emulators` の表示に置き換えます。Android SDKとエミュレーターを先にセットアップし、起動完了後は次の1コマンドでアプリを起動します。

~~~powershell
.\scripts\run_android.ps1
~~~

起動済みのエミュレーターが1台の場合、その端末だけを対象にタイムゾーンを `Asia/Tokyo` に設定し、自動タイムゾーンをOFFにします。設定値とUTCオフセット（+0900）を確認してから `flutter pub get` と `flutter run` を実行します。失敗時は診断情報を表示して停止します。実機には設定を適用しません。

複数のエミュレーターが接続されている場合は、`adb devices` で確認したIDを明示します（以下は例）。

~~~powershell
.\scripts\run_android.ps1 -DeviceId emulator-5554
~~~

**通常起動の注意：** 現在はGoogle Driveの接続先情報とCloudFrontの `releases/webp-current.json` を使うため、ネットワークが必要です。CMSのローカルサーバーは不要です。データ取得や検証が失敗した場合は、別データへ自動切り替えせず停止します。

### Androidエミュレーターで `not enough space` と表示されたとき

`flutter run` でAPKのビルドは成功したのに、インストール時に次のエラーが出る場合は、**PC側のFlutterビルド容量ではなく、Androidエミュレーターの内部ストレージ（通常 `/data`）が不足**しています。

```text
adb.exe: failed to install ... Requested internal only, but not enough space
```

まず `flutter devices` または `adb devices` でエミュレーターのIDを確認し、対象を明示して空き容量を調べます。

~~~powershell
adb devices
adb -s emulator-5554 shell df -h /data
adb -s emulator-5554 shell pm list packages -3
~~~

`emulator-5554` は実際のデバイスIDに変更してください。`df` の `Avail` 列が空き容量、`pm list packages -3` が後からインストールしたアプリ一覧です。アプリを消す場合は **何を削除するか確認してから、対象パッケージを明示して操作**してください。アンインストールはそのアプリの保存データも削除します。

ディスク領域が足りなければ、Android Studio の **Device Manager** から内部ストレージの大きい新しい仮想デバイス（AVD）を作成するのが、既存エミュレーターのデータを残しながら試せる方法です。既存AVDの **Wipe Data** でも初期状態にできますが、そのAVDにあるアプリと保存データがすべて消えるので、必要なデータを確認してから選んでください。AVD内の不要アプリを個別に削除する方法もあります。

`flutter clean` はPC側のビルド成果物を消すコマンドで、AVDの内部ストレージ不足には効きません。十分な空き容量を確保したうえで、**同じデバイスID・同じビルド条件**の `flutter run` を再実行します。

~~~powershell
flutter run -d emulator-5554 -t lib/main.dart
~~~

また、Flutterがインストール失敗後に `Uninstalling old version...` と表示した場合は、古いアプリが既に削除された可能性があります。保存データが必要なら、この時点で `Wipe Data` や追加のアンインストールを実行する前に状態を確認してください。

### セリフCMSとローカルAPIを起動

~~~powershell
cd C:\Users\mail\work\kotohogu
python tools/dialogue_cms/server.py
~~~

- CMS画面：http://127.0.0.1:8765
- APIカタログ：http://127.0.0.1:8765/api/runtime/catalog

### Androidの署名済みAABを作成（Google Play向け）

~~~powershell
cd C:\Users\mail\work\kotohogu
.\scripts\build_aab.ps1
~~~

出力先：`build/app/outputs/bundle/release/app-release.aab`

事前に `android/key.properties`、アップロード用キーストア、Flutter SDK、JDK（`jarsigner` がPATHまたは `JAVA_HOME\bin` にあること）が必要です。スクリプトはアイコン生成、リリースビルド、署名検証を行い、**成功したときだけ** `pubspec.yaml` のビルド番号を更新します。

~~~powershell
git status
git add pubspec.yaml
git commit -m "Bump Android build number"
git push origin main
~~~

コミットは実際の差分を確認してから行ってください。署名鍵・`key.properties` はコミットしません。詳細は [Androidリリース手順](docs/android_release.md)。このAABは**Google Play Consoleにアップロードするファイル**であり、下記のAWSコンテンツ配信とは別です。

### CMSのキャラ・セリフ・画像・ストーリーをAWSに配信

~~~powershell
cd C:\Users\mail\work\kotohogu
aws sts get-caller-identity --profile new-aws
python tools/aws/publish_content.py --stack kotohogu-content --region ap-northeast-1 --profile new-aws
~~~

`new-aws` はこの環境で使用していたプロファイル名の例です。実際に設定済みのAWS CLIプロファイルが異なる場合は、**2コマンドとも同じ正しい名前へ明示的に置き換え**てください。アカウントを確認できない場合はアップロードしないでください。CMSの編集内容を先に保存してください。発行に `server.py` の起動は不要です。

ツールがキャラ・セリフ・画像・イベント・ストーリーなどを検証し、S3へ不変リリースを転送・照合したあと、最後にCloudFront用の `releases/webp-current.json` を更新します。発行結果のURLとCloudFrontの `releases/webp-current.json` を確認してください。**Google Driveの `kotohogu_api.txt` は毎回編集しません**。対象ファイルを `main` にpushするとGitHub Actionsの **Publish AWS content** からも配信されます。詳細は [AWS配信手順](tools/aws/README.md)。

### 停止・確認

`flutter run` とCMSサーバーはそれぞれのPowerShellで `Ctrl+C` で停止できます。実行前後に `git status` で変更状態を確認し、エラーが出たら原因を確認してから同じコマンドを再実行してください。


## アプリを起動する

リポジトリのルートで実行します。

```powershell
git clone https://github.com/kaeruko/kotohogu.git
cd kotohogu
flutter pub get
flutter devices
flutter run -t lib/main.dart
```

複数デバイスがある場合は `flutter run -d <device-id> -t lib/main.dart` で指定してください。Flutter SDKやAndroid SDK／Xcodeのセットアップは利用する環境に応じて事前に行います。

**現在の通常起動はネットワーク接続が必要です。** アプリは起動時にGoogle Driveの公開テキストからCloudFrontの接続先を特定し、そのCloudFrontの `releases/webp-current.json` から最新の不変リリースを確定して配信データを取得します。Drive・`releases/webp-current.json`・JSONの取得や検証に失敗した場合はエラーを表示して止まり、別のデータへ暗黙に切り替えません。

### アプリアイコン

**元画像は `assets/icon/icon.png` の1枚**です。Android・Web用の生成設定は `pubspec.yaml` の `flutter_launcher_icons`、iOS用は `ios_app_icon_config.yaml` にあります。

ローカルでAndroid/Webのアイコンを再生成したい場合は、リポジトリのルートで次を実行してください。

```powershell
flutter pub get
dart run flutter_launcher_icons -f pubspec.yaml
```

`main` の画像・設定変更時には GitHub Actions の **Sync launcher icons** が Android の `mipmap-*/ic_launcher.png` と Web のアイコン／favicon を生成し、差分があればコミットします。これにより開発中のAndroidアプリも生成済みのアイコンを使えます。

iOSの `ios/` プロジェクトはリポジトリに含まず、**iOS App Store IPA** の実行時に `flutter create` で作成してから `dart run flutter_launcher_icons -f ios_app_icon_config.yaml` を実行します。したがって、iOS用画像をGitへ保存する必要はありません。既に端末にインストール済みのアイコンが古い場合は、新しいビルドを再インストールして確認してください。

### ローカルCMSを起動する

住民のプロフィール、居住エリア、セリフ、表示条件などを編集するCMSは、Python標準ライブラリで動く**ローカル専用**のツールです。

```powershell
python tools/dialogue_cms/server.py
```

ブラウザで **http://127.0.0.1:8765** を開きます。停止するにはターミナルで `Ctrl+C` を押します。

CMSでは、主に次の内容を扱えます。

- 住民の登録・設定（名前、プロフィール、画像フォルダ、居住エリア、ガチャ登場など）
- セリフの作成と自動採番、優先順位、初回限定表示
- 累計ミッション・達成当日・日付・曜日・ことほぎ・既読セリフ・同席住民などの条件
- 条件のAND/OR、掛け合い、仮の条件でのプレビュー

保存すると、`assets/characters/characters.json` と `assets/dialogues/dialogues.json` に加えて、必要な場合は `lib/resident_collection.dart` と `pubspec.yaml` のCMS管理領域を更新します。

**CMSで保存してもGitHubや公開アプリは自動更新されません。** 変更ファイルを確認し、テストしてからGitへコミットしてください。既存キャラのID・セリフIDは保存データや既読判定に関係するため、安易に変更しないでください。

住民追加時のスプライト規約、検証方法、ローカル配信プレビューは [セリフCMSの詳しい使い方](tools/dialogue_cms/README.md) を参照してください。

### ローカルの配信データを本編で確認する

Androidエミュレーターなら、CMSを起動したまま別のターミナルで次を実行します。

```powershell
flutter run -t lib/main.dart --dart-define=KOTOHOGU_LOCAL_CONTENT_URL=http://10.0.2.2:8765
```

`10.0.2.2` はAndroidエミュレーターからホストPCへ接続するためのアドレスです。実機用のURLではありません。この上書き指定は**非リリースビルド専用**で、リリースビルドに指定するとエラーになります。

**ガチャの新規住民IDはAWS配信に対応**：通常アプリでは同じCloudFrontの `api/runtime/catalog` の `inGacha` がONの住民から等確率で抽選します。未コンパイルの新住民IDでも、所持回数・ガチャ費用はこれまでの端末セーブに保存され、住民一覧や屋外のまちでは配信画像・初対面セリフを利用します。以前から所持している住民IDは変更しません。所持者がいる住民はガチャから外してもカタログから削除せず、`inGacha=false` にしてください。不整合なIDや欠落した住民データがある場合は停止します。特定のキャラに紐づく旧イベント、屋内施設の専用配置、条件付きの通常会話、ホーム演出などは引き続きアプリ側の対応が必要な場合があります。

## コンテンツ配信（AWS + Google Drive）

アプリのコンテンツ公開は、ローカルCMSと次の仕組みを組み合わせています。

**おやすみクラブもAWS配信に対応**：新しいアプリでは `api/runtime/oyasumi` を住民カタログと同じ不変リリースから検証して読みます。進行条件・会話・出演する既存住民の組み合わせ・新しい章は `assets/events/oyasumi_club.json` と `followupChapters` で管理し、以降はAWSの内容更新だけで反映できます。配信に必要な初回のアプリバージョン更新は一度だけ必要です。配信エラー時は内蔵データに黙って戻りません。

新しい章の出演者は**現時点でアプリ側にイベント用住民として登録されているIDのみ**指定できます（ガチャの動的住民IDとは別の制限です）。既読章のID・順序を変更すると既存セーブが解釈できなくなるため、章の追加は `followupChapters` と `stages` の末尾へ行います。既存の第5段階 `settling` と第6段階 `koala` は順序固定です。

```text
ローカルCMS（住民・セリフ・画像）
          ↓
tools/aws/publish_content.py
          ↓
非公開S3 → CloudFront（固定リリースURL）
          ↑
Google Driveの kotohogu_api.txt に接続先URLを記載
          ↑
アプリがDriveの接続先からCloudFront /releases/webp-current.jsonを読み、最新リリースを取得
```

配信するJSON・スプライトは検証後に**内容に基づく不変のリリースパス**へアップロードされます。`releases/webp-current.json` は最新版を指し、新しいアプリはGoogle Driveに保存した接続先URLからこのポインタを取得して参照するリリースを決めます。これにより、**普段のCMS更新ではAWSへのアップロードだけでよく、Google Driveの変更は不要**です。旧アプリ用の /current.json と配信済みリリースは保持します。

住民・セリフ・スプライトなどの配信対象を `main` へpushすると、GitHub Actions の **Publish AWS content** が自動発行します。必要なら `main` ブランチから手動実行もできます。GitHub OIDC の短期認証を使うため、AWSアクセスキーをGitHubへ保存する必要はありません。公開前にCMS・発行ツール・Flutter側の配信契約を検証し、公開後にCloudFrontの `releases/webp-current.json` とマニフェストまで確認します。

ローカルから発行する場合の例：

```powershell
$awsProfile = 'kotohogu' # 実際に設定したAWS CLIプロファイル名に変更
python tools/aws/publish_content.py --stack kotohogu-content --region ap-northeast-1 --profile $awsProfile
```

発行後、CloudFrontの `/releases/webp-current.json` が更新されます。**既存の `kotohogu_api.txt` は書き換えないでください**。新しいアプリではそこに記載されたURLのCloudFrontドメインから最新版を取得します。発行時に出る `Pinned release base URL` は特定のリリースを手動確認するためにも利用できます。

初回のインフラ構築、AWS権限、公開内容の検証、Drive共有設定については [AWS配信の手順](tools/aws/README.md) を参照してください。認証情報、署名鍵、パスワードはGitへコミットしないでください。

## テスト

リポジトリのルートで実行します。

```powershell
flutter pub get
flutter analyze
flutter test
python -m unittest discover -s tools/dialogue_cms -p "test_*.py"
python -m unittest discover -s tools/aws -p "test_*.py"
python -m unittest discover -s tools/android -p "test_*.py"
```

GitHub Actionsでは、Flutterの解析・テスト・WebビルドやPythonのテストを実行します。ローカルCMSによるJSON更新や住民追加の後は、少なくともCMSテスト・`flutter analyze`・`flutter test` を確認してください。

## 主なディレクトリ

| パス | 内容 |
| --- | --- |
| `lib/` | Flutterアプリ本体、ミッション、ガチャ、会話、まち、セーブ処理 |
| `assets/characters/` | 住民台帳とスプライト |
| `assets/dialogues/` | CMSで編集するセリフと条件 |
| `assets/kotohogu/` | まち・施設背景、UI素材 |
| `tools/dialogue_cms/` | ローカルCMSとそのテスト |
| `tools/aws/` | CloudFormation、コンテンツ発行ツール |
| `tools/android/`、`tools/ios/` | 配布ビルド支援 |
| `test/` | Flutterのユニット／Widgetテスト |
| `docs/` | 開発・公開・仕様の詳細ドキュメント |

## 配布ビルド

- **Android（AAB）**：GitHub Actionsの `Android signed AAB`、または `scripts/build_aab.ps1`。署名確認後にビルド番号を更新します。詳しくは [Androidリリース手順](docs/android_release.md)。
- **iOS（IPA / TestFlight）**：GitHub Actionsの `iOS TestFlight (Build and Upload)` で署名付きIPAを生成し、そのままTestFlightへアップロードします。`enable_developer_menu` をONにしたテスト専用ビルドでは、「メニュー」内に開発メニューへの入口が表示されます。公開版は必ずOFFでビルドしてください。詳しくは [iOSリリース手順](docs/ios_release.md)。

ストアへの公開・審査提出は自動では行いません。

## 設計で大切にしていること

**「できなかった日」ではなく、「できた行動」を祝うこと。**

- できなかった日を責めたり、記録が途切れたことで罰を与えたりしない。
- 誰かの体力や生活状況と競わせない。少しだけできたことも尊重する。
- 介護が必要な状態を「努力不足」とみなさない。
- 健康情報は根拠と不確実性を区別し、効果を保証しない。
- 保存や配信データが壊れたときは、勝手に別の値や別のデータへ差し替えず、原因を確認できるようにする。

コトホグは、疾病の診断・治療や、個人の医療費・介護費削減を予測するアプリではありません。アプリ内に表示する研究由来の参考推計も、**その人が今回のミッションによって削減した金額**を表すものではありません（実装・前提は `lib/social_security_estimate.dart`）。

健康情報の考え方の参考：

- [WHO: Healthy ageing and functional ability](https://www.who.int/news-room/questions-and-answers/item/healthy-ageing-and-functional-ability)
- [NICE NG16: Dementia, disability and frailty in later life](https://www.nice.org.uk/guidance/ng16/chapter/Recommendations)
- [Lancet Commission (2024): Dementia prevention, intervention, and care](https://pubmed.ncbi.nlm.nih.gov/39096926/)

---

**自分を大切にした今日を、まちのみんなと祝おう。**

### 朝の体操などの時限イベントの配信

対応版アプリは同じ不変リリースの `api/runtime/timed-events` から開催時刻・出演者・位置・足踏み・朝の体操専用セリフと同席条件を読み込みます。`assets/events/timed_events.json` と `assets/dialogues/dialogues.json` を更新して main にpushすると Publish AWS content が配信します。起動し直すか、まちの再読み込みボタンで反映されます。既存のアプリには対応版への更新が一度必要です。配信失敗時は内蔵設定に戻りません。参加者はアプリに登録済みの住民に限ります。通常の住民会話・新規キャラの特殊演出は別仕様です。

### デバッグで所持キャラクターを編集する

開発用メニューの「所持キャラクターを選ぶ」で、ガチャ対象の住民を無料で獲得・解除できます。配信限定の住民も同じ所持台帳に記録し、通常のまち・時間イベント・施設・会話判定が動きます。変更・既読は実際のセーブに保存され、初期住民2人は解除不可です。解除時はその住民の全重複分を取り除き、消費済みの抽選回数を `debugRemovedDraws` に保持するため残高は変わりません。この追加項目を含むデバッグセーブは旧版への移行に対応しません。美容室の独立した強制開放プレビューは従来どおりです。

### コーチからかもにいさんへの引き継ぎ

`037_tora` は引退済みのIDとして残します。ガチャ・まち・拍手・配信カタログには登場しません。公民館の体操教室は `057_kamo` が引き継ぎます。新しいアプリで旧セーブを読み込むとコーチの獲得数をかもにいさんに合算し、消費済みの抽選回数とことほぎ残高を保持します。旧コーチの達成会話3本の既読も新IDに引き継ぎます。初回挨拶は新しい住民として読めます。旧アプリの公民館表示は更新されないため、アプリの再ビルドとコンテンツ配信の両方が必要です。

### キャラクター画像

PNG・WebPの原画を分割すると、各コマと再構成シートを可逆圧縮WebPで出力します。一括版では同じ出力名の入力が複数あると分割前に停止します。原画と確認用GIFは保管し、Flutterには実行用の各コマだけを登録します。通常キャラの一覧はCMSで保存すると更新されます。体操・着席などの追加ポーズは pubspec.yaml のCMS生成範囲外に個別登録してください。

### スプライト分割時の位置調整

`assets/characters/Split-KotohoguSprites.ps1` に `-Align` を指定できます。`Keep`（既定）は従来の位置を維持、`Center` は各288×288コマのキャラ本体を上下左右中央に、`BottomCenter` は左右中央かつ本体の最下端をy=264（下24pxの余白）に揃えます。本体はアルファ5%超の最大8近傍前景連結成分を基準にし、離れたエフェクトは中心計算から除外しますが画像全体を一緒に移動します。本体とつながったエフェクトは区別できません。歩行の上下動を維持したい場合は `Keep`、座りポーズには `BottomCenter` を推奨します。`-AlphaNoisePercent 2` を明示すると不透明度2%以下の画素を完全透過にします（既定0、許容0〜4の整数）。位置調整による縮尺変更はありません。本体を特定できないコマ・境界に接したコマ・移動後に効果線を含めて収まらないコマはエラーで停止します。既存フォルダは上書きしません。途中で停止した場合は出力フォルダが残ります。

```powershell
cd C:\Users\mail\work\kotohogu\assets\characters
.\Split-KotohoguSprites.ps1 -InputPng '.\006_kuma_sitting_sheet_4x4.png' -Name '006_kuma_sitting' -Align BottomCenter -AlphaNoisePercent 2
```

一括分割でも `-Align Center` / `-Align BottomCenter` と `-AlphaNoisePercent` を指定できます。ファイル命名・GIF生成は従来どおりです。再構成シートとGIFで確認してください。

### 公園のベンチと居眠り

昼の通常の公園では、だいくさん（右のベンチ、30秒休憩、5回に1回居眠り）とかもにいさん（左のベンチ、15秒休憩、居眠りなし）が散歩→移動→着席→散歩を繰り返します。会話を始めると居眠りを解除し、その休憩中は再び眠りません。イベント・夜景・アニメーション軽減中はベンチ演出を行いません。かもにいさんは未整列の既存素材のため、座り正面1コマのみ使用し、実測した本体の中心・足元で補正します。現在の座標・時間は `lib/park_bench.dart` のアプリ内設定です（AWSによる変更には未対応）。新規画像を含むため再ビルドが必要です。右下に居眠りポーズがある4×4シートは分割時に `-IncludeSleep` を指定すると `sleep_front_01.webp` も生成されます。通常の15コマシートでは指定しません。
