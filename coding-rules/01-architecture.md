# アーキテクチャ原則

**最終更新**: 2025年10月26日

このドキュメントでは、CardConnect Pro の基本的なアーキテクチャ設計思想と、フロントエンド・バックエンドの責任分離について説明します。

---

## 📋 目次

1. [技術スタック](#技術スタック)
2. [アーキテクチャ概要](#アーキテクチャ概要)
3. [責任分離の原則](#責任分離の原則)
4. [データフロー](#データフロー)
5. [ディレクトリ構成](#ディレクトリ構成)

---

## 技術スタック

### フロントエンド
- **Framework**: Next.js 14 (App Router)
- **Language**: TypeScript
- **UI Library**: React 18
- **Styling**: Tailwind CSS
- **State Management**: React Hooks (useState, useContext)
- **Form Handling**: React Hook Form
- **Validation**: Zod

### バックエンド
- **Runtime**: Next.js API Routes (Server-side)
- **Language**: TypeScript
- **Authentication**: Firebase Auth
- **Database**: Cloud Firestore
- **Admin SDK**: Firebase Admin SDK
- **AI/LLM**: Anthropic Claude API

### インフラ
- **Hosting**: Vercel
- **Database**: Firebase (Firestore)
- **Authentication**: Firebase Auth
- **Storage**: Firebase Storage (予定)

---

## アーキテクチャ概要

### 全体構成図
```
┌─────────────────────────────────────────────────────────┐
│                     ユーザー                              │
└───────────────────┬─────────────────────────────────────┘
                    │
                    ↓
┌─────────────────────────────────────────────────────────┐
│              フロントエンド (React/Next.js)               │
│  ┌────────────────────────────────────────────────┐    │
│  │ Components (UI表示・ユーザー操作)                │    │
│  │  - 入力バリデーション (UX用)                     │    │
│  │  - 状態管理                                      │    │
│  │  - 権限による表示制御                            │    │
│  └────────────────────────────────────────────────┘    │
└───────────────────┬─────────────────────────────────────┘
                    │ fetch API
                    │ + Authorization: Bearer <ID Token>
                    ↓
┌─────────────────────────────────────────────────────────┐
│           バックエンド (Next.js API Routes)              │
│  ┌────────────────────────────────────────────────┐    │
│  │ API Endpoints (lib/api/)                        │    │
│  │  1. ID Token 検証                               │    │
│  │  2. 認可チェック (Owner/Member)                  │    │
│  │  3. バリデーション                               │    │
│  │  4. ビジネスロジック実行                         │    │
│  │  5. Firestore 読み書き                          │    │
│  │  6. AI処理 (Claude API)                         │    │
│  └────────────────────────────────────────────────┘    │
└───────────────────┬─────────────────────────────────────┘
                    │
        ┌───────────┴───────────┐
        ↓                       ↓
┌──────────────────┐    ┌──────────────────┐
│  Firebase Auth   │    │  Cloud Firestore │
│  - ID Token発行   │    │  - データ永続化   │
│  - Custom Claims │    │  - セキュリティ   │
└──────────────────┘    └──────────────────┘
```

### 基本原則

#### 1. クライアント・サーバー分離
- **フロントエンド**: UIとUXに集中
- **バックエンド**: ビジネスロジックとデータ処理

#### 2. 認証・認可の二段構え
- **認証 (Authentication)**: 「あなたは誰？」→ Firebase Auth
- **認可 (Authorization)**: 「あなたは何ができる？」→ Custom Claims + Firestore

#### 3. ゼロトラストセキュリティ
- フロントエンドは信頼しない
- すべてのAPIで認証・認可をチェック
- Firestoreセキュリティルールで二重防御

---

## 責任分離の原則

### バックエンド（lib/api/）が責任を持つもの

#### 1. 認証・認可
```typescript
// ✅ バックエンドで実施
const { uid, workspaceId } = await verifyAuth(req);
if (!await isOwner(uid, workspaceId)) {
  return res.status(403).json({ error: 'OWNER_ONLY' });
}
```

#### 2. データベース操作
```typescript
// ✅ バックエンドですべてのFirestore操作
await admin.firestore()
  .collection(`workspaces/${workspaceId}/cards`)
  .add(data);
```

#### 3. ビジネスロジック
```typescript
// ✅ バックエンドで計算・判定
const analysis = await analyzeRelationships(businessCardId);
const suggestions = await generateAISuggestions(context);
```

#### 4. AI処理・LLM呼び出し
```typescript
// ✅ バックエンドでAPI呼び出し
const response = await anthropic.messages.create({
  model: 'claude-3-5-sonnet-20241022',
  messages: [{ role: 'user', content: prompt }]
});
```

#### 5. トランザクション処理
```typescript
// ✅ バックエンドで整合性を保証
await admin.firestore().runTransaction(async (transaction) => {
  // 複数のドキュメントを一括更新
});
```

#### 6. バリデーション（最終判定）
```typescript
// ✅ バックエンドで必ず検証
const result = businessCardSchema.safeParse(req.body);
if (!result.success) {
  return res.status(400).json({ error: 'INVALID_INPUT' });
}
```

---

### フロントエンド（components/）が責任を持つもの

#### 1. UI表示・レンダリング
```typescript
// ✅ フロントエンドでUIを構築
export function RelationshipCard({ relationship }: Props) {
  return (
    <div className="card">
      <h3>{relationship.type}</h3>
      <p>{relationship.memo}</p>
    </div>
  );
}
```

#### 2. ユーザーインタラクション
```typescript
// ✅ フロントエンドでユーザー操作を受け付け
const handleSubmit = async (e: React.FormEvent) => {
  e.preventDefault();
  await fetchApi('/api/relationships', { method: 'POST', body: ... });
};
```

#### 3. 状態管理
```typescript
// ✅ フロントエンドでUI状態を管理
const [isLoading, setIsLoading] = useState(false);
const [relationships, setRelationships] = useState([]);
const [error, setError] = useState<string | null>(null);
```

#### 4. 初期バリデーション（UX改善用）
```typescript
// ✅ フロントエンドで即座にフィードバック
const validateEmail = (email: string) => {
  if (!email.includes('@')) {
    setError('有効なメールアドレスを入力してください');
    return false;
  }
  return true;
};
```
**注意**: これはUX改善のためであり、セキュリティ的な検証はバックエンドで必ず実施。

#### 5. 表示フォーマット
```typescript
// ✅ フロントエンドで表示用に整形
const formattedDate = new Date(relationship.date).toLocaleDateString('ja-JP');
const displayName = user.displayName || 'Unknown User';
```

#### 6. 権限による表示制御
```typescript
// ✅ フロントエンドでUI要素の表示・非表示
const { user } = useAuth();
const canDelete = user?.role === 'owner';

return (
  <div>
    {canDelete && <button onClick={handleDelete}>削除</button>}
  </div>
);
```
**注意**: これは表示制御のみ。実際の削除処理の権限チェックはバックエンドで必須。

---

## データフロー

### パターン1: データ取得（GET）
```
1. ユーザーがページを開く
   ↓
2. フロントエンド: useEffect でマウント時に実行
   ↓
3. Firebase Auth から ID Token 取得
   ↓
4. fetch('/api/relationships?cardId=xxx', {
     headers: { Authorization: 'Bearer <token>' }
   })
   ↓
5. バックエンド: verifyAuth(req) で認証
   ↓
6. バックエンド: isMember() で認可チェック
   ↓
7. バックエンド: Firestore からデータ取得
   ↓
8. バックエンド: JSON でレスポンス
   ↓
9. フロントエンド: setState でデータ保存
   ↓
10. フロントエンド: UI に表示
```

### パターン2: データ作成（POST）
```
1. ユーザーがフォームに入力
   ↓
2. フロントエンド: 初期バリデーション（UX用）
   ↓
3. ユーザーが送信ボタンをクリック
   ↓
4. フロントエンド: handleSubmit 実行
   ↓
5. Firebase Auth から ID Token 取得
   ↓
6. fetch('/api/relationships', {
     method: 'POST',
     headers: { Authorization: 'Bearer <token>' },
     body: JSON.stringify({ workspaceId, ...data })
   })
   ↓
7. バックエンド: verifyAuth(req) で認証
   ↓
8. バックエンド: isMember() で認可チェック
   ↓
9. バックエンド: workspaceId 一致確認
   ↓
10. バックエンド: バリデーション（Zod等）
   ↓
11. バックエンド: Firestore に書き込み
   ↓
12. バックエンド: 成功レスポンス
   ↓
13. フロントエンド: UI更新（リスト再取得 or 楽観的更新）
```

### パターン3: データ削除（DELETE）
```
1. ユーザーが削除ボタンをクリック
   ↓
2. フロントエンド: confirm() で確認
   ↓
3. Firebase Auth から ID Token 取得
   ↓
4. fetch('/api/relationships/123', {
     method: 'DELETE',
     headers: { Authorization: 'Bearer <token>' }
   })
   ↓
5. バックエンド: verifyAuth(req) で認証
   ↓
6. バックエンド: isOwner() で認可チェック ★重要
   ↓
7. バックエンド: Firestore から削除
   ↓
8. バックエンド: 成功レスポンス
   ↓
9. フロントエンド: UI更新（削除した要素を非表示）
```

---

## ディレクトリ構成
```
src/
├─ app/                                 # Next.js App Router
│  ├─ (auth)/                           # 認証グループ
│  │  ├─ login/
│  │  └─ signup/
│  │
│  ├─ (dashboard)/                      # ダッシュボードグループ
│  │  ├─ layout.tsx                     # 認証必須レイアウト
│  │  ├─ page.tsx                       # ダッシュボードトップ
│  │  ├─ cards/                         # 名刺管理
│  │  ├─ deals/                         # 案件管理
│  │  └─ settings/                      # 設定
│  │
│  └─ api/                              # API Routes
│     ├─ relationships/
│     │  ├─ route.ts                    # GET, POST
│     │  └─ [id]/
│     │     └─ route.ts                 # PUT, DELETE
│     ├─ cards/
│     └─ deals/
│
├─ components/                          # React コンポーネント
│  ├─ ui/                               # 汎用UIコンポーネント
│  │  ├─ Button.tsx
│  │  ├─ Modal.tsx
│  │  └─ Card.tsx
│  │
│  ├─ features/                         # 機能別コンポーネント
│  │  ├─ relationships/
│  │  │  ├─ RelationshipCard.tsx
│  │  │  ├─ RelationshipModal.tsx
│  │  │  └─ RelationshipTimeline.tsx
│  │  ├─ cards/
│  │  └─ deals/
│  │
│  └─ layouts/                          # レイアウトコンポーネント
│     ├─ Header.tsx
│     ├─ Sidebar.tsx
│     └─ DashboardLayout.tsx
│
├─ lib/                                 # ライブラリ・ユーティリティ
│  ├─ api/                              # バックエンドロジック
│  │  ├─ auth.ts                        # 認証・認可ヘルパー
│  │  ├─ errors.ts                      # エラーハンドリング
│  │  ├─ relationships/
│  │  │  ├─ crud.ts                     # CRUD操作
│  │  │  ├─ ai-suggestions.ts          # AI処理
│  │  │  └─ utils.ts
│  │  ├─ cards/
│  │  └─ deals/
│  │
│  ├─ firebase.ts                       # Firebase クライアント初期化
│  ├─ firebase-admin.ts                 # Firebase Admin 初期化
│  ├─ api-client.ts                     # API呼び出しユーティリティ
│  └─ utils.ts                          # 汎用ユーティリティ
│
├─ hooks/                               # カスタムフック
│  ├─ useAuth.ts                        # 認証状態管理
│  ├─ useWorkspace.ts                   # ワークスペース情報
│  └─ usePermissions.ts                 # 権限チェック
│
└─ types/                               # 型定義
   ├─ index.ts                          # 共通型
   ├─ api.ts                            # APIレスポンス型
   └─ models.ts                         # データモデル型
```

### ディレクトリの役割

#### `app/` - ルーティング
- Next.js App Router によるページ定義
- `(auth)`, `(dashboard)` はルートグループ（URL には影響しない）
- `api/` 配下は API Routes として動作

#### `components/` - UI コンポーネント
- **ui/**: ボタン、モーダルなど汎用的なUI
- **features/**: 機能ごとの複合コンポーネント
- **layouts/**: ページレイアウト

#### `lib/api/` - バックエンドロジック
- **すべてのビジネスロジックはここに配置**
- 機能ごとにフォルダを分ける
- `auth.ts`, `errors.ts` は共通ヘルパー

#### `hooks/` - カスタムフック
- 認証状態、権限チェックなどロジックを再利用

#### `types/` - 型定義
- フロント・バック共通の型定義

---

## 実装時の判断基準

### 「この処理はフロント？バック？」の判断フロー
```
┌─ この処理は何をする？
│
├─ データベースを読み書きする
│  └→ バックエンド (lib/api/)
│
├─ 権限チェックが必要
│  └→ バックエンド (lib/api/)
│
├─ AI/LLMを呼び出す
│  └→ バックエンド (lib/api/)
│
├─ 複雑な計算・判定
│  └→ バックエンド (lib/api/)
│
├─ UIの表示・非表示を切り替える
│  └→ フロントエンド (components/)
│
├─ ユーザー入力を受け付ける
│  └→ フロントエンド (components/)
│
└─ 日付や文字列を整形する
   └→ フロントエンド (components/)
```

---

## よくある実装ミス

### ❌ NG: フロントでFirestore直接操作
```typescript
// components/RelationshipModal.tsx
import { doc, setDoc } from 'firebase/firestore';
import { db } from '@/lib/firebase';

const handleSubmit = async () => {
  // ❌ これは絶対NG
  await setDoc(doc(db, 'relationships', id), data);
};
```

**問題点:**
- 認証・認可チェックがない
- バリデーションがない
- Firestoreセキュリティルールのみが頼り
- トランザクションが使えない

### ✅ OK: API経由で操作
```typescript
// components/RelationshipModal.tsx
import { fetchApi } from '@/lib/api-client';

const handleSubmit = async () => {
  // ✅ これが正しい
  await fetchApi('/api/relationships', {
    method: 'POST',
    body: JSON.stringify({ workspaceId, ...data })
  });
};
```

**利点:**
- 認証・認可が確実
- バリデーションが実施される
- ビジネスロジックが集約される
- トランザクションが使える

---

### ❌ NG: フロントで権限チェックのみ
```typescript
// components/RelationshipCard.tsx
const handleDelete = async () => {
  // フロントのチェックだけ
  if (user?.role !== 'owner') {
    alert('権限がありません');
    return;
  }
  
  // ❌ バックエンドのチェックがないと危険
  await fetch(`/api/relationships/${id}`, { method: 'DELETE' });
};
```

**問題点:**
- ブラウザの開発者ツールで簡単に回避できる
- 直接APIを叩けば削除できてしまう

### ✅ OK: フロント（表示制御）+ バック（実チェック）
```typescript
// components/RelationshipCard.tsx
const { user } = useAuth();
const canDelete = user?.role === 'owner';

const handleDelete = async () => {
  // ✅ フロントは表示制御のみ
  await fetchApi(`/api/relationships/${id}`, { method: 'DELETE' });
};

return (
  <div>
    {/* ✅ ボタン自体を非表示 */}
    {canDelete && <button onClick={handleDelete}>削除</button>}
  </div>
);
```
```typescript
// app/api/relationships/[id]/route.ts
export async function DELETE(req: NextApiRequest, res: NextApiResponse) {
  const { uid, workspaceId } = await verifyAuth(req);
  
  // ✅ バックエンドで必ずチェック
  if (!await isOwner(uid, workspaceId)) {
    return res.status(403).json({ error: 'OWNER_ONLY' });
  }
  
  // 削除処理
}
```

---

## まとめ

### 設計原則の要約

| 原則 | 内容 |
|------|------|
| **責任分離** | フロントはUI、バックはロジック |
| **ゼロトラスト** | フロントを信頼せず、バックで検証 |
| **API経由** | すべてのDB操作はAPI経由 |
| **二重防御** | バックエンド + Firestoreルール |
| **明確な境界** | ディレクトリ構成で責任を明確化 |

### 次のステップ

このアーキテクチャ原則を理解したら、次は具体的な実装方法を学びましょう：
- [02-authentication.md](02-authentication.md) - 認証・認可の実装
- [03-authorization.md](03-authorization.md) - 権限体系の詳細
- [04-api-implementation.md](04-api-implementation.md) - API実装パターン

