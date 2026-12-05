# まちのお引っ越し（機種変更）
 
メニューまたは初回ガイドから利用。ログイン不要。旧端末で発行、新端末で内容を確認し明示的に置換する。
発行時の Progress v5 のスナップショット（名前、住民、ことほぎ、履歴、会話、ストーリー、おやすみクラブ）を対象とする。
道場の個別記録とオンライン対戦セッションは別保存のため対象外。自動バックアップではなく、旧端末を失う前に発行する必要がある。
コードは暗号学的乱数128ビット（32桁の小文字16進数）。DynamoDBにはコードのSHA-256をキーとして保存。TLS、DynamoDBの保存時暗号化、非公開テーブル、7日間の有効期限、TTL物理削除（遅延あり）。
期限内の再取得を許可するため、ネットワーク切断時にも同じコードで明示的に再確認できる。コードを知る人は復元可能。発行後の進捗は含まれない。
データ上限128 KiB。既存のProgress.decodeで検証し、保存成功前に画面状態を置き換えない。ストーリー配信版が変わった場合は既存の版管理ルールに従う。
 
## デプロイ
 
既存の対戦APIスタックを更新（API URLを変更しない）。新しいTransfersテーブルだけを追加する。利用料金あり。既存スタック名とAWSプロファイルを確認すること。
 
~~~powershell
git pull --ff-only origin main
python -m unittest discover -s tools/aws -p "test_duel_api.py" -v
if ($LASTEXITCODE -ne 0) { throw "API tests failed" }
aws sts get-caller-identity --profile kotohogu
if ($LASTEXITCODE -ne 0) { throw "AWS authentication failed" }
python tools/aws/deploy_duel.py --profile kotohogu --region ap-northeast-1 --stack kotohogu-duel
if ($LASTEXITCODE -ne 0) { throw "API deployment failed" }
flutter test test/progress_test.dart test/town_transfer_test.dart
if ($LASTEXITCODE -ne 0) { throw "Flutter tests failed" }
~~~
 
既存DuelApiUrlが lib/online_duel_api.dart のURLと一致することを確認。AWS更新後、新しいアプリを配布。
公開前に実機間で発行・復元・期限切れ・失敗時の保持を確認し、プライバシーポリシーとストアのデータ取扱い申告を更新する。API全体のスロットルは既存設定を共有するため、利用状況・予算を監視する。
