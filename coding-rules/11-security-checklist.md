# セキュリティチェックリスト

**最終更新**: 2025年10月26日

このドキュメントでは、セキュリティに関するチェック項目をまとめています。

---

## 📋 実装前チェックリスト

### 認証・認可

- [ ] すべてのAPIで `verifyAuth()` を実行
- [ ] GET/POST/PUT では `isMember()` をチェック
- [ ] DELETE/設定変更では `isOwner()` をチェック
- [ ] Custom Claims が正しく設定されている
- [ ] ID Token の期限切れをハンドリング

### API実装

- [ ] フロントからFirestoreへの直接アクセスをしていない
- [ ] すべてのAPIが認証・認可チェックを実施
- [ ] リクエストボディの `workspaceId` を検証
- [ ] バリデーションを実装（Zod等）
- [ ] エラーレスポンスが統一されている

### Firestore

- [ ] Firestoreセキュリティルールを設定済み
- [ ] APIロジックとルールが一致
- [ ] すべてのコレクションにルールを設定
- [ ] Emulatorでテスト済み

---

## 🔐 環境変数管理

### 絶対にコードに書かない
```typescript
❌ 絶対NG
const apiKey = "sk-xxxxxxxxxxxxx";
const dbPassword = "mypassword123";

✅ 環境変数を使用
const apiKey = process.env.OPENAI_API_KEY;
const dbPassword = process.env.DATABASE_PASSWORD;

// 存在チェック
if (!apiKey) {
  throw new Error('OPENAI_API_KEY is not set');
}
```

### .env ファイル管理
```bash
# .env.local（Gitにコミットしない）
OPENAI_API_KEY=sk-xxxxx
FIREBASE_ADMIN_KEY=xxxxx

# .env.example（Gitにコミットする）
OPENAI_API_KEY=your_openai_key_here
FIREBASE_ADMIN_KEY=your_firebase_key_here
```

### .gitignore 設定
```
# .gitignore
.env
.env.local
.env.*.local
```

---

## 🛡️ 入力バリデーション

### バックエンドで必須
```typescript
// すべてのPOST/PUT APIで実装
const result = schema.safeParse(req.body);
if (!result.success) {
  return NextResponse.json({ error: 'INVALID_INPUT' }, { status: 400 });
}
```

### サニタイゼーション
```typescript
// HTMLタグの除去
import DOMPurify from 'isomorphic-dompurify';
const cleanMemo = DOMPurify.sanitize(dirtyMemo);

// SQLインジェクション対策（Firestoreは自動で対策済み）
```

---

## 🚦 レート制限

### API レート制限
```typescript
// lib/api/rate-limit.ts

const rateLimitMap = new Map<string, number[]>();

export function checkRateLimit(
  uid: string,
  maxRequests = 100,
  windowMs = 60000
) {
  const now = Date.now();
  const userRequests = rateLimitMap.get(uid) || [];
  
  // 期限切れのリクエストを削除
  const validRequests = userRequests.filter(
    time => now - time < windowMs
  );
  
  if (validRequests.length >= maxRequests) {
    throw new Error('RATE_LIMIT_EXCEEDED');
  }
  
  validRequests.push(now);
  rateLimitMap.set(uid, validRequests);
}

// 使用例
export async function POST(req: NextRequest) {
  const { uid } = await verifyAuth(req);
  checkRateLimit(uid, 100, 60000); // 100req/min
  // ... 処理
}
```

---

## 🔒 機密情報の取り扱い

### ログに機密情報を出力しない
```typescript
// ❌ 悪い例
console.log('User data:', {
  email: user.email,
  password: user.password,  // パスワードをログ出力
  creditCard: user.card,    // クレカ情報をログ出力
});

// ✅ 良い例
console.log('User data:', {
  uid: user.uid,
  email: user.email,
  // 機密情報は出力しない
});
```

### エラーメッセージ
```typescript
// ❌ 悪い例：詳細なエラーを返す
return NextResponse.json({
  error: 'Database connection failed: mysql://user:pass@localhost/db'
}, { status: 500 });

// ✅ 良い例：一般的なメッセージのみ
return NextResponse.json({
  error: 'INTERNAL_SERVER_ERROR',
  message: 'サーバーエラーが発生しました'
}, { status: 500 });

// サーバー側でのみ詳細をログ
console.error('[DB Error]', detailedError);
```

---

## 🌐 CORS設定

### Next.js の設定
```typescript
// next.config.js
module.exports = {
  async headers() {
    return [
      {
        source: '/api/:path*',
        headers: [
          { key: 'Access-Control-Allow-Origin', value: 'https://yourdomain.com' },
          { key: 'Access-Control-Allow-Methods', value: 'GET,POST,PUT,DELETE' },
          { key: 'Access-Control-Allow-Headers', value: 'Content-Type,Authorization' },
        ],
      },
    ];
  },
};
```

---

## 🔍 セキュリティヘッダー

### 推奨ヘッダー
```typescript
// next.config.js
module.exports = {
  async headers() {
    return [
      {
        source: '/:path*',
        headers: [
          { key: 'X-DNS-Prefetch-Control', value: 'on' },
          { key: 'X-Frame-Options', value: 'SAMEORIGIN' },
          { key: 'X-Content-Type-Options', value: 'nosniff' },
          { key: 'Referrer-Policy', value: 'origin-when-cross-origin' },
          {
            key: 'Content-Security-Policy',
            value: "default-src 'self'; script-src 'self' 'unsafe-eval' 'unsafe-inline';"
          },
        ],
      },
    ];
  },
};
```

---

## 📊 監視・ログ

### 重要なイベントをログ
```typescript
// 認証関連
console.log('[Auth]', { action: 'login', uid, timestamp });
console.log('[Auth]', { action: 'logout', uid, timestamp });

// 権限変更
console.log('[Permission]', { action: 'role_change', targetUid, newRole, changedBy: uid });

// データ削除
console.log('[Data]', { action: 'delete', resource: 'relationship', id, deletedBy: uid });

// 異常なアクセス
console.warn('[Security]', { action: 'unauthorized_access', uid, resource });
```

---

## 💉 一般的な攻撃への対策

### XSS（クロスサイトスクリプティング）
```typescript
// ✅ React は自動的にエスケープ
<div>{userInput}</div>

// ⚠️ dangerouslySetInnerHTML は避ける
<div dangerouslySetInnerHTML={{ __html: userInput }} />

// ✅ 必要な場合はサニタイズ
import DOMPurify from 'isomorphic-dompurify';
<div dangerouslySetInnerHTML={{ __html: DOMPurify.sanitize(userInput) }} />
```

### CSRF（クロスサイトリクエストフォージェリ）
```
✅ Firebase Auth の ID Token で防御
- すべてのAPIリクエストにトークンが必要
- トークンは検証されるため、外部からの不正リクエストは防げる
```

### SQLインジェクション
```
✅ Firestore は自動的に対策済み
- パラメータは自動的にエスケープされる
- 生のクエリ文字列は使用しない仕組み
```

---

## チェックリスト（実装完了時）

### 認証・認可

- [ ] すべてのAPIで認証チェック
- [ ] 適切な権限チェック（Member/Owner）
- [ ] Custom Claims を使用
- [ ] Firestoreルールを設定

### 入力検証

- [ ] バックエンドでバリデーション
- [ ] サニタイゼーション実施
- [ ] エラーメッセージが適切

### 機密情報

- [ ] 環境変数で管理
- [ ] .gitignore に追加
- [ ] ログに機密情報を出力していない

### セキュリティヘッダー

- [ ] CORS設定
- [ ] セキュリティヘッダー設定
- [ ] XSS対策実施

### 監視

- [ ] 重要イベントをログ出力
- [ ] エラーを適切にハンドリング

---

## 緊急時の対応

### 不正アクセスを検知した場合
```
1. 該当ユーザーのトークンを無効化
2. Custom Claims をクリア
3. Firestoreルールで一時的にブロック
4. ログを確認し、影響範囲を特定
5. 必要に応じてユーザーに通知
```

### 機密情報が漏洩した場合
```
1. 即座にキーをローテーション（APIキー等）
2. 影響を受けたユーザーを特定
3. パスワードリセットを促す
4. インシデントレポート作成
```

---

## 次のステップ

- [02-authentication.md](02-authentication.md) - 認証詳細
- [03-authorization.md](03-authorization.md) - 権限詳細
- [06-firestore-security.md](06-firestore-security.md) - Firestoreルール

