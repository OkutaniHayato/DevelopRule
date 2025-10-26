# 認証・認可

**最終更新**: 2025年10月26日

このドキュメントでは、CardConnect Pro における認証（Authentication）と認可（Authorization）の仕組みと実装方法を説明します。

---

## 📋 目次

1. [認証と認可の違い](#認証と認可の違い)
2. [Firebase Authentication の仕組み](#firebase-authentication-の仕組み)
3. [Custom Claims による認可](#custom-claims-による認可)
4. [認証フロー](#認証フロー)
5. [実装パターン](#実装パターン)
6. [トラブルシューティング](#トラブルシューティング)

---

## 認証と認可の違い

### 認証（Authentication）: 「あなたは誰？」

ユーザーが本人であることを確認するプロセス。
```typescript
// 例: ログイン
const userCredential = await signInWithEmailAndPassword(auth, email, password);
// → 「このメール・パスワードの組み合わせは正しい = あなたは○○さんです」
```

### 認可（Authorization）: 「あなたは何ができる？」

認証されたユーザーが特定の操作を実行する権限があるかを確認するプロセス。
```typescript
// 例: 削除権限チェック
if (user.role !== 'owner') {
  throw new Error('この操作はOwnerのみ実行できます');
}
// → 「あなたはMemberなので削除できません」
```

### CardConnect Pro における適用
```
1. 認証: Firebase Auth
   └─ メール・パスワード、Google OAuth等でログイン

2. 認可: Custom Claims + Firestore
   └─ workspaceId と role で権限を判定
```

---

## Firebase Authentication の仕組み

### ID Token とは

ユーザーがログインすると、Firebase Auth が **ID Token** を発行します。これは JWT（JSON Web Token）形式の署名付きトークンです。
```
ID Token の構造:

eyJhbGciOiJSUzI1NiIsImtpZCI6Ij...  ← Header
.eyJ1aWQiOiJ1c2VyMTIzIiwid29ya3...  ← Payload (uid, workspaceId等)
.SflKxwRJSMeKKF2QT4fwpMeJf36P...   ← Signature（改ざん検知）
```

### ID Token に含まれる情報
```typescript
{
  uid: "user123",                    // ユーザーID
  email: "user@example.com",         // メールアドレス
  email_verified: true,              // メール確認済みか
  iat: 1698765432,                   // 発行日時
  exp: 1698769032,                   // 有効期限（1時間）
  
  // Custom Claims（後述）
  workspaceId: "workspace-abc",      // 所属ワークスペース
  role: "owner"                      // ロール
}
```

### ID Token のライフサイクル
```
1. ユーザーログイン
   ↓
2. Firebase Auth が ID Token 発行（有効期限: 1時間）
   ↓
3. フロントエンドが ID Token を取得
   ↓
4. API リクエストに Bearer Token として送信
   ↓
5. バックエンドで検証
   ↓
6. 有効期限切れ → Firebase SDK が自動的にリフレッシュ
```

---

## Custom Claims による認可

### Custom Claims とは

ID Token に独自の情報（カスタムクレーム）を追加できる仕組みです。CardConnect Pro では以下を格納します：
```typescript
{
  workspaceId: "workspace-abc",  // 所属ワークスペース
  // 将来的に複数ワークスペース対応する場合
  // workspaceIds: { "ws1": true, "ws2": true }
}
```

### なぜ Custom Claims を使うのか

#### メリット
1. **パフォーマンス**: 毎回Firestoreにアクセスせずに権限チェック可能
2. **セキュリティ**: Firestoreルール内でも利用可能
3. **シンプル**: ID Token 検証だけで workspaceId が取得できる

#### 注意点
1. **サイズ制限**: 1000バイトまで
2. **更新頻度**: 頻繁に変更するデータには不向き
3. **即時反映されない**: トークンが期限切れになるまで古い情報が残る（最大1時間）

---

## 認証フロー

### 全体フロー図
```
┌─────────────┐
│ ユーザー     │
└──────┬──────┘
       │ 1. ログイン
       ↓
┌─────────────────────────┐
│ Firebase Auth           │
│  - メール・パスワード    │
│  - Google OAuth         │
└──────┬──────────────────┘
       │ 2. ID Token 発行
       │    (uid + Custom Claims)
       ↓
┌─────────────────────────┐
│ フロントエンド           │
│  - ID Token 保存         │
│  - 自動リフレッシュ       │
└──────┬──────────────────┘
       │ 3. API リクエスト
       │    Authorization: Bearer <ID Token>
       ↓
┌─────────────────────────┐
│ バックエンド (API)       │
│  ┌─────────────────┐   │
│  │ verifyAuth()    │   │
│  │  ├ Token検証     │   │
│  │  ├ uid取得      │   │
│  │  └ workspaceId  │   │
│  └─────────────────┘   │
│  ┌─────────────────┐   │
│  │ isMember()      │   │
│  │ isOwner()       │   │
│  └─────────────────┘   │
└──────┬──────────────────┘
       │ 4. 権限確認
       ↓
┌─────────────────────────┐
│ Firestore               │
│  workspaces/            │
│    {workspaceId}/       │
│      members/{uid}      │
│        role: "owner"    │
└─────────────────────────┘
```

### フロー詳細

#### 1. ログイン時
```typescript
// フロントエンド: ログイン処理
import { signInWithEmailAndPassword } from 'firebase/auth';
import { auth } from '@/lib/firebase';

const handleLogin = async (email: string, password: string) => {
  try {
    // 1. Firebase Auth でログイン
    const userCredential = await signInWithEmailAndPassword(auth, email, password);
    const user = userCredential.user;
    
    // 2. ID Token を取得（Custom Claims が含まれる）
    const idToken = await user.getIdToken();
    
    // 3. Custom Claims を確認
    const tokenResult = await user.getIdTokenResult();
    const workspaceId = tokenResult.claims.workspaceId;
    
    if (!workspaceId) {
      // ワークスペース未設定の場合の処理
      throw new Error('ワークスペースが設定されていません');
    }
    
    // 4. ダッシュボードへリダイレクト
    router.push('/dashboard');
  } catch (error) {
    console.error('Login error:', error);
    setError('ログインに失敗しました');
  }
};
```

#### 2. API リクエスト時
```typescript
// フロントエンド: API呼び出し
import { auth } from '@/lib/firebase';

const fetchApi = async (url: string, options = {}) => {
  // 1. 現在のユーザーを取得
  const user = auth.currentUser;
  if (!user) {
    throw new Error('ログインが必要です');
  }
  
  // 2. ID Token を取得（必要に応じて自動リフレッシュ）
  const idToken = await user.getIdToken();
  
  // 3. Authorization ヘッダーに含めて送信
  const response = await fetch(url, {
    ...options,
    headers: {
      'Content-Type': 'application/json',
      'Authorization': `Bearer ${idToken}`,
      ...options.headers,
    },
  });
  
  if (!response.ok) {
    throw new Error('API request failed');
  }
  
  return response.json();
};
```

#### 3. バックエンドでの検証
```typescript
// バックエンド: ID Token 検証
import { admin } from '@/lib/firebase-admin';
import { NextApiRequest } from 'next';

export async function verifyAuth(req: NextApiRequest) {
  // 1. Authorization ヘッダーから Token を抽出
  const authHeader = req.headers.authorization;
  if (!authHeader || !authHeader.startsWith('Bearer ')) {
    throw new Error('UNAUTHORIZED');
  }
  
  const idToken = authHeader.split('Bearer ')[1];
  
  try {
    // 2. Firebase Admin SDK で検証
    const decodedToken = await admin.auth().verifyIdToken(idToken);
    
    // 3. uid と workspaceId を取得
    const uid = decodedToken.uid;
    const workspaceId = decodedToken.workspaceId;
    
    // 4. workspaceId の存在確認
    if (!workspaceId) {
      throw new Error('WORKSPACE_NOT_FOUND');
    }
    
    return {
      uid,
      workspaceId,
      decodedToken
    };
  } catch (error) {
    if (error.code === 'auth/id-token-expired') {
      throw new Error('TOKEN_EXPIRED');
    }
    if (error.code === 'auth/argument-error') {
      throw new Error('INVALID_TOKEN');
    }
    throw new Error('UNAUTHORIZED');
  }
}
```

---

## 実装パターン

### パターン1: Custom Claims の設定（初回ワークスペース作成時）
```typescript
// lib/api/workspace/create.ts
import { admin } from '@/lib/firebase-admin';

/**
 * 新規ワークスペース作成 + Custom Claims 設定
 */
export async function createWorkspace(req: NextApiRequest, res: NextApiResponse) {
  try {
    const { uid } = await verifyAuth(req);
    const { name, companyName } = req.body;
    
    // 1. ワークスペースを作成
    const workspaceRef = admin.firestore().collection('workspaces').doc();
    const workspaceId = workspaceRef.id;
    
    await workspaceRef.set({
      name,
      companyName,
      createdBy: uid,
      createdAt: admin.firestore.FieldValue.serverTimestamp()
    });
    
    // 2. メンバーとして追加（Owner）
    await admin.firestore()
      .doc(`workspaces/${workspaceId}/members/${uid}`)
      .set({
        uid,
        role: 'owner',
        joinedAt: admin.firestore.FieldValue.serverTimestamp()
      });
    
    // 3. Custom Claims を設定 ★重要
    await admin.auth().setCustomUserClaims(uid, {
      workspaceId: workspaceId
    });
    
    return res.status(201).json({
      workspaceId,
      message: '再ログインしてください' // Custom Claims 反映のため
    });
  } catch (error) {
    return handleApiError(res, error);
  }
}
```

### パターン2: メンバー招待時の Custom Claims 設定
```typescript
// lib/api/workspace/invite.ts

/**
 * ワークスペースにメンバーを招待
 */
export async function inviteMember(req: NextApiRequest, res: NextApiResponse) {
  try {
    const { uid, workspaceId } = await verifyAuth(req);
    
    // Owner権限チェック
    if (!await isOwner(uid, workspaceId)) {
      return res.status(403).json({ error: 'OWNER_ONLY' });
    }
    
    const { email, role = 'member' } = req.body;
    
    // 1. メールアドレスからユーザーを検索
    const invitedUser = await admin.auth().getUserByEmail(email);
    const invitedUid = invitedUser.uid;
    
    // 2. メンバーとして追加
    await admin.firestore()
      .doc(`workspaces/${workspaceId}/members/${invitedUid}`)
      .set({
        uid: invitedUid,
        role,
        invitedBy: uid,
        joinedAt: admin.firestore.FieldValue.serverTimestamp()
      });
    
    // 3. Custom Claims を設定
    await admin.auth().setCustomUserClaims(invitedUid, {
      workspaceId: workspaceId
    });
    
    // 4. 招待メール送信（TODO: SendGrid等）
    
    return res.status(200).json({
      message: 'メンバーを招待しました',
      invitedUid
    });
  } catch (error) {
    return handleApiError(res, error);
  }
}
```

### パターン3: 権限チェックヘルパー関数
```typescript
// lib/api/auth.ts

import { admin } from './firebase-admin';
import { NextApiRequest } from 'next';

export interface AuthContext {
  uid: string;
  workspaceId: string;
  decodedToken: admin.auth.DecodedIdToken;
}

/**
 * ID Token を検証し、認証コンテキストを返す
 */
export async function verifyAuth(req: NextApiRequest): Promise<AuthContext> {
  const authHeader = req.headers.authorization?.split('Bearer ')[1];
  
  if (!authHeader) {
    throw new Error('UNAUTHORIZED');
  }

  const decodedToken = await admin.auth().verifyIdToken(authHeader);
  const workspaceId = decodedToken.workspaceId;

  if (!workspaceId) {
    throw new Error('WORKSPACE_NOT_FOUND');
  }

  return {
    uid: decodedToken.uid,
    workspaceId,
    decodedToken
  };
}

/**
 * ワークスペースのメンバーかチェック
 */
export async function isMember(uid: string, workspaceId: string): Promise<boolean> {
  const memberDoc = await admin.firestore()
    .doc(`workspaces/${workspaceId}/members/${uid}`)
    .get();
  
  return memberDoc.exists;
}

/**
 * ワークスペースの Owner かチェック
 */
export async function isOwner(uid: string, workspaceId: string): Promise<boolean> {
  const memberDoc = await admin.firestore()
    .doc(`workspaces/${workspaceId}/members/${uid}`)
    .get();
  
  if (!memberDoc.exists) {
    return false;
  }
  
  return memberDoc.get('role') === 'owner';
}

/**
 * リクエストボディの workspaceId が一致するかチェック
 */
export function validateWorkspaceId(reqWorkspaceId: string, authWorkspaceId: string): void {
  if (reqWorkspaceId !== authWorkspaceId) {
    throw new Error('WORKSPACE_MISMATCH');
  }
}

/**
 * ユーザー情報を取得
 */
export async function getUserInfo(uid: string, workspaceId: string) {
  const memberDoc = await admin.firestore()
    .doc(`workspaces/${workspaceId}/members/${uid}`)
    .get();
  
  if (!memberDoc.exists) {
    throw new Error('NOT_MEMBER');
  }
  
  return {
    uid,
    role: memberDoc.get('role') as 'owner' | 'member',
    joinedAt: memberDoc.get('joinedAt'),
  };
}
```

### パターン4: API エンドポイントでの使用例
```typescript
// app/api/relationships/route.ts

import { NextRequest, NextResponse } from 'next/server';
import { verifyAuth, isMember, validateWorkspaceId } from '@/lib/api/auth';
import { admin } from '@/lib/firebase-admin';

export async function GET(req: NextRequest) {
  try {
    // 1. 認証
    const { uid, workspaceId } = await verifyAuth(req);
    
    // 2. メンバーチェック
    if (!await isMember(uid, workspaceId)) {
      return NextResponse.json(
        { error: 'NOT_MEMBER' },
        { status: 403 }
      );
    }
    
    // 3. データ取得
    const { searchParams } = new URL(req.url);
    const businessCardId = searchParams.get('businessCardId');
    
    const snapshot = await admin.firestore()
      .collection(`workspaces/${workspaceId}/relationships`)
      .where('businessCardId', '==', businessCardId)
      .orderBy('date', 'desc')
      .get();
    
    const relationships = snapshot.docs.map(doc => ({
      id: doc.id,
      ...doc.data()
    }));
    
    return NextResponse.json({ data: relationships });
  } catch (error) {
    return handleApiError(error);
  }
}

export async function POST(req: NextRequest) {
  try {
    // 1. 認証
    const { uid, workspaceId } = await verifyAuth(req);
    
    // 2. メンバーチェック
    if (!await isMember(uid, workspaceId)) {
      return NextResponse.json(
        { error: 'NOT_MEMBER' },
        { status: 403 }
      );
    }
    
    // 3. リクエストボディ取得
    const body = await req.json();
    
    // 4. workspaceId 一致確認
    validateWorkspaceId(body.workspaceId, workspaceId);
    
    // 5. データ作成
    const docRef = await admin.firestore()
      .collection(`workspaces/${workspaceId}/relationships`)
      .add({
        ...body,
        createdBy: uid,
        createdAt: admin.firestore.FieldValue.serverTimestamp()
      });
    
    return NextResponse.json(
      { id: docRef.id, success: true },
      { status: 201 }
    );
  } catch (error) {
    return handleApiError(error);
  }
}
```

---

## トラブルシューティング

### 問題1: Custom Claims が反映されない

**症状:**
```typescript
const tokenResult = await user.getIdTokenResult();
console.log(tokenResult.claims.workspaceId); // undefined
```

**原因:**
- Custom Claims 設定直後は、既存の ID Token には反映されない
- ID Token は最大1時間キャッシュされる

**解決策:**
```typescript
// 強制的に Token をリフレッシュ
const idToken = await user.getIdToken(true); // true = forceRefresh

// または、ユーザーに再ログインを促す
await signOut(auth);
// 「設定が完了しました。再度ログインしてください」
```

---

### 問題2: Token 検証エラー

**症状:**
```
Error: Firebase ID token has expired.
```

**原因:**
- ID Token の有効期限（1時間）が切れている

**解決策:**
```typescript
// フロントエンド: getIdToken() は自動的にリフレッシュする
const idToken = await user.getIdToken(); // 期限切れなら自動更新

// バックエンド: エラーハンドリング
try {
  const decodedToken = await admin.auth().verifyIdToken(idToken);
} catch (error) {
  if (error.code === 'auth/id-token-expired') {
    return res.status(401).json({
      error: 'TOKEN_EXPIRED',
      message: '再度ログインしてください'
    });
  }
}
```

---

### 問題3: workspaceId が取得できない

**症状:**
```typescript
const { workspaceId } = await verifyAuth(req);
// workspaceId が undefined
```

**原因:**
- Custom Claims が設定されていない
- ユーザーがどのワークスペースにも属していない

**解決策:**
```typescript
export async function verifyAuth(req: NextApiRequest) {
  const decodedToken = await admin.auth().verifyIdToken(idToken);
  const workspaceId = decodedToken.workspaceId;
  
  // workspaceId の存在確認を追加
  if (!workspaceId) {
    throw new Error('WORKSPACE_NOT_FOUND');
  }
  
  return { uid: decodedToken.uid, workspaceId, decodedToken };
}

// API側でエラーハンドリング
catch (error) {
  if (error.message === 'WORKSPACE_NOT_FOUND') {
    return res.status(403).json({
      error: 'WORKSPACE_NOT_FOUND',
      message: 'ワークスペースに参加してください'
    });
  }
}
```

---

### 問題4: 複数タブで同時ログインしている場合

**症状:**
- タブAでログアウト
- タブBでAPIリクエストするとエラー

**原因:**
- Firebase Auth の状態は複数タブで同期される
- `auth.currentUser` が null になる

**解決策:**
```typescript
// フロントエンド: onAuthStateChanged でリアルタイム監視
import { onAuthStateChanged } from 'firebase/auth';

useEffect(() => {
  const unsubscribe = onAuthStateChanged(auth, (user) => {
    if (!user) {
      // ログアウトされた
      router.push('/login');
    }
  });
  
  return () => unsubscribe();
}, []);
```

---

## チェックリスト

### API実装時の認証・認可チェックリスト

- [ ] すべてのAPIエンドポイントで `verifyAuth()` を呼び出している
- [ ] GET/POST/PUT 操作で `isMember()` をチェックしている
- [ ] DELETE/設定変更操作で `isOwner()` をチェックしている
- [ ] リクエストボディの `workspaceId` と Token の `workspaceId` を照合している
- [ ] エラーハンドリングが適切に実装されている
- [ ] ログが出力されている

### Custom Claims 設定時のチェックリスト

- [ ] ワークスペース作成時に Custom Claims を設定している
- [ ] メンバー招待時に Custom Claims を設定している
- [ ] Custom Claims 設定後、ユーザーに再ログインを促している
- [ ] Custom Claims のサイズが1000バイト以下である

---

## まとめ

### 認証・認可の流れ（再掲）
```
1. ログイン → Firebase Auth が ID Token 発行
2. Custom Claims に workspaceId を格納
3. APIリクエスト → Authorization ヘッダーに Token 付与
4. バックエンド → verifyAuth() で Token 検証
5. バックエンド → isMember() / isOwner() で権限チェック
6. 処理実行 or エラーレスポンス
```

### 次のステップ

認証・認可の仕組みを理解したら、次は権限体系の詳細を学びましょう：
- [03-authorization.md](03-authorization.md) - 権限マトリクスと実装
- [04-api-implementation.md](04-api-implementation.md) - API実装パターン

