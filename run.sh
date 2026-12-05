#!/usr/bin/env bash
# s3vectors-embed-cli の動作確認スクリプト。
#
# 前提:
#   - s3vectors-embed-cli インストール済み (pipx / uv tool / mise の pipx backend など)
#       例: mise use -g pipx:s3vectors-embed-cli
#   - AWS の your-profile プロファイルなど s3vectors:* 権限を持つプロファイルが設定済み
#   - Bedrock の amazon.titan-embed-text-v2:0 へのアクセス権が有効化済み
#
# 使い方:
#   ./run.sh
#
# 実行後にリソースを残したくない場合は最後の cleanup セクションのコメントを外してください。

set -euo pipefail

# ===== 設定 =====
BUCKET="s3-vectors-123456789012"
INDEX="my-index"
MODEL="amazon.titan-embed-text-v2:0"
PROFILE="${AWS_PROFILE:-${AWS_DEFAULT_PROFILE:-your-profile}}"

# AWS_ACCESS_KEY_ID が設定されているとプロファイルを上書きしてしまうので念のためunset
unset AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY
export AWS_PROFILE="$PROFILE"

echo "=== 1. ベクトルインデックス作成 ==="
aws s3vectors create-index \
  --vector-bucket-name "$BUCKET" \
  --index-name "$INDEX" \
  --data-type float32 \
  --dimension 1024 \
  --distance-metric cosine

echo ""
echo "=== 2. インデックス確認 ==="
aws s3vectors get-index \
  --vector-bucket-name "$BUCKET" \
  --index-name "$INDEX"

echo ""
echo "=== 3. 単一テキストの登録 ==="
s3vectors-embed put \
  --vector-bucket-name "$BUCKET" \
  --index-name "$INDEX" \
  --model-id "$MODEL" \
  --text-value "Amazon S3 Vectorsはベクトルストレージサービスです" \
  --key "doc-s3vectors"

echo ""
echo "=== 4. サンプルテキストファイルの準備 ==="
mkdir -p documents
cat > documents/sample1.txt <<'EOF'
ベクトルデータベースは大量のベクトルデータを高速に検索できるストレージシステムです。
セマンティック検索やRAGの基盤として広く利用されています。
EOF
cat > documents/sample2.txt <<'EOF'
RAG（Retrieval-Augmented Generation）は、検索とLLMによる生成を組み合わせた手法です。
ナレッジベースから関連情報を取り出してプロンプトに含めることで、より正確な回答を生成できます。
EOF
cat > documents/sample3.txt <<'EOF'
Amazon Titan Text Embeddings V2は1024次元の埋め込みベクトルを生成するモデルです。
日本語にも対応しており、Bedrock経由でセマンティック検索やクラスタリングに活用できます。
EOF
ls -la documents/

echo ""
echo "=== 5. ワイルドカードで複数ファイルを一括登録 ==="
s3vectors-embed put \
  --vector-bucket-name "$BUCKET" \
  --index-name "$INDEX" \
  --model-id "$MODEL" \
  --text "./documents/*.txt" \
  --filename-as-key \
  --metadata '{"source": "local-docs"}'

echo ""
echo "=== 6. シンプルな類似度検索（JSON出力 + 距離あり）==="
s3vectors-embed query \
  --vector-bucket-name "$BUCKET" \
  --index-name "$INDEX" \
  --model-id "$MODEL" \
  --text-value "ベクトルデータベース" \
  --k 5 \
  --return-metadata \
  --return-distance

echo ""
echo "=== 7. テーブル形式で表示 ==="
s3vectors-embed query \
  --vector-bucket-name "$BUCKET" \
  --index-name "$INDEX" \
  --model-id "$MODEL" \
  --text-value "ベクトルデータベース" \
  --k 5 \
  --output table
  

echo ""
echo "=== 8. メタデータフィルタ（source==local-docs）==="
s3vectors-embed query \
  --vector-bucket-name "$BUCKET" \
  --index-name "$INDEX" \
  --model-id "$MODEL" \
  --text-value "ベクトル" \
  --filter '{"source": {"$eq": "local-docs"}}' \
  --k 5 \
  --return-metadata

# ===== Cleanup（必要に応じて）=====
# echo ""
# echo "=== cleanup: インデックス削除 ==="
# aws s3vectors delete-index \
#   --vector-bucket-name "$BUCKET" \
#   --index-name "$INDEX"
