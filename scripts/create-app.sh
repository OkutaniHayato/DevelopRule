#!/bin/bash

PROJECT_NAME=$1

if [ -z "$PROJECT_NAME" ]; then
  echo "❌ プロジェクト名を指定してください"
  echo "使い方: create-nextjs-project my-project"
  exit 1
fi

echo "🚀 Creating $PROJECT_NAME..."
echo ""

# 1. Next.js作成
npx create-next-app@latest "$PROJECT_NAME" \
  --typescript \
  --tailwind \
  --app \
  --no-src-dir \
  --import-alias "@/*"

# 2. コーディング規則をコピー
echo ""
echo "📖 Adding coding rules..."
mkdir -p "$PROJECT_NAME/docs"
cp -r ~/Alpaca/DevelopRule/coding-rules "$PROJECT_NAME/docs/"

# 3. Git初期化
cd "$PROJECT_NAME"
git init
git add .
git commit -m "Initial commit with coding rules"

echo ""
echo "✅ 完了！"
echo ""
echo "📚 コーディング規則: $PROJECT_NAME/docs/coding-rules/"
echo ""