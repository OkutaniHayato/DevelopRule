#!/bin/bash

echo "🚀 Next.js開発環境をセットアップ中..."
echo ""

# 1. コーディング規則をダウンロード
echo "📥 Downloading coding rules..."
git clone https://github.com/OkutaniHayato/DevelopRule.git ~/Alpaca/DevelopRule

# 2. スクリプトをコピー
echo "📝 Setting up script..."
cp ~/Alpaca/DevelopRule/scripts/create-app.sh ~/create-nextjs-project.sh
chmod +x ~/create-nextjs-project.sh

# 3. エイリアス登録
if ! grep -q "create-nextjs-project" ~/.zshrc 2>/dev/null; then
  echo 'alias create-nextjs-project="$HOME/create-nextjs-project.sh"' >> ~/.zshrc
  echo "✅ Alias added to ~/.zshrc"
fi

if [ -f ~/.bashrc ]; then
  if ! grep -q "create-nextjs-project" ~/.bashrc; then
    echo 'alias create-nextjs-project="$HOME/create-nextjs-project.sh"' >> ~/.bashrc
    echo "✅ Alias added to ~/.bashrc"
  fi
fi

echo ""
echo "✅ インストール完了！"
echo ""
echo "次のステップ:"
echo "  source ~/.zshrc"
echo "  create-nextjs-project my-project"
echo ""