# 章別問題を追加・配信する

ホームの「章ごとの問題」は、各章の問題・五択・正解・解説・図・教材リンクを個別に更新できます。以下のコマンドは `crane-app` 直下で実行します。

## 第2章に問題を追加する例

1. `CraneExam/Resources/chapter_practice_2.json` の問題を例に、追加分だけをJSON配列として `questions.json` に用意します。既存の問題を修正するときは章ファイルの該当項目を直接編集します。
2. 新規問題には `text`、`choices`（5件）、`answer`（1〜5）、`explanation`、`refs` を指定します。`refs` の `section` と `blockID` は教材の参照先です。`no` は追記時に自動採番され、`subject` は章に応じて補われます。既存の問題番号は並べ替えや文章修正をしても維持してください。端末は章と問題番号で学習履歴を識別します。
3. 設問図は `figImg`、解説図は `figImgExp` に拡張子なしの名前を指定します。PNG・JPGは `CraneExam/Resources/images/` に置きます。既存の図を使い回せます。図の改訂版は新しい名前で置くと、ほかの教材で表示中の版も維持できます。

```powershell
python tools/publish_chapter_practice.py --chapter 2 --append questions.json
python tools/publish_chapter_practice.py --chapter 2 --plan
python tools/publish_chapter_practice.py --chapter 2 --publish
```

最初のコマンドはローカルへの追記です。`--plan` は既存のR2設定で本番の教材リンクと公開差分を確認します。`--publish` は参照する図、章データ、配信目録の順に更新し、最後にアプリが使う公開URLから取得して照合します。配信が途中で止まったときは同じコマンドを再実行できます。

複数章をまとめるときは `--chapter 1 3` のように指定します。章を省略すると全4章を対象にします。引数なしではローカルの検証だけを行います。新しい教材アンカーを参照する問題は、対応する教材を先に公開してください。配信後は章ファイル・新しい図と、`python tools/content_manifest.py` で更新した同梱目録をリポジトリに保存すると、次のビルドにも同じ問題が入ります。

この機能を搭載したアプリは起動時・再表示時に差分を取得します。設定から手動更新もできます。新問は「未回答」に加わり、解答中の練習では開始時の問題セットを使います。
