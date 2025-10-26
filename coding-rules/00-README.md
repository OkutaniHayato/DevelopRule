# コーディング規則 - スタートガイド

**対象**: 開発チーム・AIエージェント  
**最終更新**: 2025年10月26日  
**プロジェクト**: CardConnect Pro

このドキュメント群は、CardConnect Pro の開発における実装ルール・パターン・ベストプラクティスを定めています。

---

## 📚 ドキュメント構成

| ファイル | 内容 | 読むタイミング |
|---------|------|--------------|
| **00-README.md** | このファイル。全体像と使い方 | 最初に必読 |
| [01-architecture.md](01-architecture.md) | アーキテクチャ原則・設計思想 | 実装前に必読 |
| [02-authentication.md](02-authentication.md) | 認証・認可の詳細実装 | API実装時 |
| [03-authorization.md](03-authorization.md) | 権限体系・ロール定義 | 権限関連実装時 |
| [04-api-implementation.md](04-api-implementation.md) | API実装パターン集 | API実装時 |
| [05-frontend-implementation.md](05-frontend-implementation.md) | フロントエンド実装パターン | UI実装時 |
| [06-firestore-security.md](06-firestore-security.md) | Firestoreセキュリティルール | DB設計・変更時 |
| [07-validation.md](07-validation.md) | バリデーションルール | 入力処理実装時 |
| [08-data-operations.md](08-data-operations.md) | データ操作（トランザクション等） | 複雑なDB処理時 |
| [09-error-handling.md](09-error-handling.md) | エラーハンドリング・ロギング | エラー処理実装時 |
| [10-naming-conventions.md](10-naming-conventions.md) | 命名規則 | 常時参照 |
| [11-security-checklist.md](11-security-checklist.md) | セキュリティチェックリスト | 実装前・レビュー時 |
| [99-implementation-checklist.md](99-implementation-checklist.md) | 実装チェックリスト | 実装完了時 |

---

## 🎯 シーン別クイックガイド

### 新しいAPI実装時

**読む順序:**
1. [01-architecture.md](01-architecture.md) - 責任分離の原則を確認
2. [02-authentication.md](02-authentication.md) - 認証フローを理解
3. [03-authorization.md](03-authorization.md) - 必要な権限を確認
4. [04-api-implementation.md](04-api-implementation.md) - 実装パターンを参照
5. [../examples/api/](../examples/api/) - コード例をコピー
6. [99-implementation-checklist.md](99-implementation-checklist.md) - 最終確認

**最低限これだけは:**
- ✅ すべてのAPIに `verifyAuth()` を実装
- ✅ DELETE操作には `isOwner()` チェック
- ✅ GET/POST/PUTには `isMember()` チェック

---

### フロントエンド実装時

**読む順序:**
1. [01-architecture.md](01-architecture.md) - フロントの責任範囲を確認
2. [05-frontend-implementation.md](05-frontend-implementation.md) - 実装パターンを参照
3. [03-authorization.md](03-authorization.md) - 表示制御の権限確認
4. [../examples/frontend/](../examples/frontend/) - コード例をコピー
5. [99-implementation-checklist.md](99-implementation-checklist.md) - 最終確認

**最低限これだけは:**
- ✅ Firestoreへの直接アクセスは禁止
- ✅ すべてのAPI呼び出しに `Authorization` ヘッダー
- ✅ 権限チェックは表示制御のみ（実ロジックはバックエンド）

---

### Firestoreルール変更時

**読む順序:**
1. [06-firestore-security.md](06-firestore-security.md) - 現在のルールを確認
2. [03-authorization.md](03-authorization.md) - 権限マトリクスと整合性確認
3. [11-security-checklist.md](11-security-checklist.md) - セキュリティ確認

**最低限これだけは:**
- ✅ APIロジックとFirestoreルールが一致している
- ✅ すべてのコレクションに適切なルール設定
- ✅ テスト環境で動作確認

---

### エラー対応・デバッグ時

**読む順序:**
1. [09-error-handling.md](09-error-handling.md) - エラーコードを確認
2. ログからエラーコードを特定
3. 該当する実装ガイドを参照

**最低限これだけは:**
- ✅ エラーコードが統一されている
- ✅ ログに必要な情報が含まれている

---

## 🚀 クイックスタート

### 初めて開発する方
```bash
# 1. このファイルを読む（今ここ）
# 2. アーキテクチャを理解
$ cat docs/coding-rules/01-architecture.md

# 3. 権限体系を理解
$ cat docs/coding-rules/03-authorization.md

# 4. 実装開始（シーン別ガイド参照）
```

### AIエージェントに実装を依頼する場合
```bash
# パターン1: 新規API実装
$ claude "docs/coding-rules/02-authentication.md と
         docs/coding-rules/04-api-implementation.md を参照して、
         関係履歴の一覧取得APIを実装してください。
         実装先: src/app/api/relationships/route.ts"

# パターン2: テンプレート使用
$ claude "docs/templates/api-endpoint.template.ts をコピーして、
         src/app/api/deals/route.ts を作成してください"

# パターン3: 既存コード修正
$ claude "docs/coding-rules/11-security-checklist.md を参照して、
         src/app/api/relationships/[id]/route.ts に
         レート制限を追加してください"
```

---

## 📖 読む順序の推奨

### レベル1: 必読（すべての開発者）
1. **このファイル** - 全体像
2. [01-architecture.md](01-architecture.md) - 設計思想
3. [03-authorization.md](03-authorization.md) - 権限体系

### レベル2: 実装時に参照
- API実装時 → [02](02-authentication.md), [04](04-api-implementation.md)
- フロントエンド実装時 → [05](05-frontend-implementation.md)
- データ処理時 → [08](08-data-operations.md)

### レベル3: 必要に応じて参照
- [07](07-validation.md), [09](09-error-handling.md), [10](10-naming-conventions.md)

---

## ⚠️ 絶対に守るべきルール（3つだけ）

### 1. フロントエンドから Firestore に直接アクセスしない
```typescript
// ❌ 絶対NG
await setDoc(doc(db, 'cards', id), data);

// ✅ 必ずAPI経由
await fetch('/api/cards', { method: 'POST', body: JSON.stringify(data) });
```

### 2. すべてのAPIで認証チェックを実施
```typescript
// ✅ 必須パターン
export async function handler(req, res) {
  const { uid, workspaceId } = await verifyAuth(req);
  // ...処理
}
```

### 3. DELETE操作はOwnerのみ
```typescript
// ✅ 必須パターン
if (!await isOwner(uid, workspaceId)) {
  return res.status(403).json({ error: 'OWNER_ONLY' });
}
```

---

## 🔄 ドキュメント更新ルール

### いつ更新するか
- 新しい実装パターンが確立した時
- セキュリティルールが変更された時
- よくある実装ミスが見つかった時
- アーキテクチャが変更された時

### どう更新するか
```bash
# 1. 該当ファイルを編集
# 2. 変更履歴を記録
# 3. チームに共有
git commit -m "docs: 認証フローにレート制限を追加"
```

### 更新の責任者
- アーキテクチャ変更: テックリード
- 実装パターン追加: 各開発者
- セキュリティルール: テックリード + レビュアー

---

## 💡 Tips

### 実装前の確認事項
- [ ] どのAPIが必要か明確か？
- [ ] 必要な権限は何か？（Owner/Member）
- [ ] トランザクションが必要か？
- [ ] ページネーションが必要か？
- [ ] レート制限が必要か？

### 実装後の確認事項
- [ ] [99-implementation-checklist.md](99-implementation-checklist.md) を確認
- [ ] Firestoreルールとの整合性確認
- [ ] エラーハンドリングは適切か？
- [ ] ログは出力されているか？
- [ ] セキュリティチェックリストを確認

---

## 📞 困った時は

1. **該当するドキュメントを探す** - 上記の表から該当ファイルを参照
2. **examples/ フォルダを見る** - 実装例をコピー
3. **チェックリストで確認** - [99-implementation-checklist.md](99-implementation-checklist.md)
4. **チームに相談** - Slack #dev チャンネル

---

## 📝 用語集

| 用語 | 意味 |
|------|------|
| **Workspace** | 1社＝1ワークスペース。データの境界 |
| **Owner** | ワークスペースの管理者。すべての操作可能 |
| **Member** | ワークスペースのメンバー。削除・設定変更は不可 |
| **Custom Claims** | Firebase Auth のカスタム属性（workspaceId等） |
| **ID Token** | Firebase Auth の認証トークン |
| **verifyAuth()** | ID Token を検証し、uid/workspaceId を取得する関数 |

---

**次のステップ**: [01-architecture.md](01-architecture.md) を読んで、アーキテクチャの全体像を理解しましょう。

