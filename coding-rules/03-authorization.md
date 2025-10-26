# 権限体系

**最終更新**: 2025年10月26日

このドキュメントでは、CardConnect Pro における権限（Authorization）の体系と実装方法を説明します。

---

## 📋 目次

1. [ロール定義](#ロール定義)
2. [権限マトリクス](#権限マトリクス)
3. [権限チェック早見表](#権限チェック早見表)
4. [実装パターン](#実装パターン)
5. [ワークスペース管理](#ワークスペース管理)
6. [よくある質問](#よくある質問)

---

## ロール定義

CardConnect Pro では、シンプルな **2段階のロール** を採用しています。

### ロール一覧
```typescript
type UserRole = 'owner' | 'member';
```

| ロール | 説明 | 人数制限 |
|--------|------|---------|
| **owner** | ワークスペースの管理者。すべての操作が可能 | 最低1人必須 |
| **member** | ワークスペースの一般メンバー。閲覧・編集のみ | 制限なし |

### データ構造
```typescript
// types/index.ts

export type UserRole = 'owner' | 'member';

export interface WorkspaceMember {
  uid: string;                    // ユーザーID
  email: string;                  // メールアドレス
  displayName: string | null;     // 表示名
  role: UserRole;                 // ロール
  joinedAt: Timestamp;            // 参加日時
  invitedBy?: string;             // 招待者のuid（owner以外）
}

export interface Workspace {
  id: string;                     // ワークスペースID
  name: string;                   // ワークスペース名
  companyName: string;            // 会社名
  createdBy: string;              // 作成者のuid
  createdAt: Timestamp;           // 作成日時
  updatedAt: Timestamp;           // 更新日時
}
```

### Firestore のデータ配置
```
workspaces/
  {workspaceId}/
    ├─ name: "株式会社サンプル"
    ├─ companyName: "サンプル商事"
    ├─ createdBy: "user123"
    ├─ createdAt: Timestamp
    └─ updatedAt: Timestamp
    
    members/
      {uid}/
        ├─ uid: "user123"
        ├─ email: "user@example.com"
        ├─ displayName: "山田太郎"
        ├─ role: "owner"
        ├─ joinedAt: Timestamp
        └─ invitedBy: null
      
      {uid2}/
        ├─ uid: "user456"
        ├─ role: "member"
        └─ invitedBy: "user123"
    
    businessCards/
      {cardId}/
        └─ ...
    
    relationships/
      {relationshipId}/
        └─ ...
    
    deals/
      {dealId}/
        └─ ...
```

---

## 権限マトリクス

### 基本操作の権限

| 操作カテゴリ | 具体的な操作 | owner | member |
|-------------|------------|-------|--------|
| **データ閲覧** | 名刺・関係履歴・案件の表示 | ✅ | ✅ |
| **データ作成** | 名刺・関係履歴・案件の新規作成 | ✅ | ✅ |
| **データ更新** | 名刺・関係履歴・案件の編集 | ✅ | ✅ |
| **データ削除** | 名刺・関係履歴・案件の削除 | ✅ | ❌ |
| **ワークスペース設定** | ワークスペース名・会社名の変更 | ✅ | ❌ |
| **メンバー管理** | メンバーの招待・削除・ロール変更 | ✅ | ❌ |
| **AI機能** | AI提案の実行・分析の閲覧 | ✅ | ✅ |
| **エクスポート** | データのエクスポート | ✅ | ✅ |

### 詳細操作別の権限

#### 名刺管理

| 操作 | owner | member | 備考 |
|------|-------|--------|------|
| 名刺一覧表示 | ✅ | ✅ | |
| 名刺詳細表示 | ✅ | ✅ | |
| 名刺作成 | ✅ | ✅ | OCRスキャン含む |
| 名刺編集 | ✅ | ✅ | 全員の名刺を編集可能 |
| 名刺削除 | ✅ | ❌ | Ownerのみ |
| 名刺検索 | ✅ | ✅ | |
| タグ付け | ✅ | ✅ | |

#### 関係履歴

| 操作 | owner | member | 備考 |
|------|-------|--------|------|
| 履歴表示 | ✅ | ✅ | |
| 履歴作成 | ✅ | ✅ | 商談・架電・メールなど |
| 履歴編集 | ✅ | ✅ | 全員の履歴を編集可能 |
| 履歴削除 | ✅ | ❌ | Ownerのみ |
| AI提案表示 | ✅ | ✅ | 次のアクション提案 |

#### 案件管理

| 操作 | owner | member | 備考 |
|------|-------|--------|------|
| 案件一覧表示 | ✅ | ✅ | |
| 案件詳細表示 | ✅ | ✅ | |
| 案件作成 | ✅ | ✅ | |
| 案件編集 | ✅ | ✅ | ステージ変更含む |
| 案件削除 | ✅ | ❌ | Ownerのみ |
| 売上予測表示 | ✅ | ✅ | |

#### ワークスペース管理

| 操作 | owner | member | 備考 |
|------|-------|--------|------|
| 設定表示 | ✅ | ✅ | 閲覧のみ |
| 設定変更 | ✅ | ❌ | 名前・会社名など |
| メンバー一覧表示 | ✅ | ✅ | |
| メンバー招待 | ✅ | ❌ | |
| メンバー削除 | ✅ | ❌ | |
| ロール変更 | ✅ | ❌ | Member → Owner等 |
| ワークスペース削除 | ✅ | ❌ | 全データ削除 |

---

## 権限チェック早見表

### 実装時の判断フロー
```
この操作は何？
│
├─ データの閲覧・作成・編集
│  └→ isMember() でチェック
│     ✅ メンバーなら OK
│
└─ データの削除・設定変更・メンバー管理
   └→ isOwner() でチェック
      ✅ Ownerなら OK
      ❌ Memberなら FORBIDDEN
```

### API実装時の早見表

| HTTPメソッド | 操作 | 必要な権限チェック | チェック関数 |
|-------------|------|------------------|-------------|
| **GET** | 閲覧 | メンバーであること | `isMember(uid, workspaceId)` |
| **POST** | 作成 | メンバーであること | `isMember(uid, workspaceId)` |
| **PUT / PATCH** | 更新 | メンバーであること | `isMember(uid, workspaceId)` |
| **DELETE** | 削除 | **Ownerであること** | `isOwner(uid, workspaceId)` |

### 特殊な操作

| 操作 | 必要な権限 | チェック関数 |
|------|----------|-------------|
| ワークスペース設定変更 | Owner | `isOwner()` |
| メンバー招待 | Owner | `isOwner()` |
| メンバー削除 | Owner | `isOwner()` |
| ロール変更 | Owner | `isOwner()` |
| Owner の譲渡 | 現在の Owner | `isOwner()` + 特別処理 |

---

## 実装パターン

### パターン1: 権限チェック関数（再掲）
```typescript
// lib/api/auth.ts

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
 * ユーザーのロールを取得
 */
export async function getUserRole(uid: string, workspaceId: string): Promise<UserRole | null> {
  const memberDoc = await admin.firestore()
    .doc(`workspaces/${workspaceId}/members/${uid}`)
    .get();
  
  if (!memberDoc.exists) {
    return null;
  }
  
  return memberDoc.get('role') as UserRole;
}
```

### パターン2: API での権限チェック（Member権限）
```typescript
// app/api/relationships/route.ts

import { NextRequest, NextResponse } from 'next/server';
import { verifyAuth, isMember } from '@/lib/api/auth';

export async function GET(req: NextRequest) {
  try {
    // 1. 認証
    const { uid, workspaceId } = await verifyAuth(req);
    
    // 2. Member権限チェック
    if (!await isMember(uid, workspaceId)) {
      return NextResponse.json(
        { error: 'NOT_MEMBER', message: 'このワークスペースのメンバーではありません' },
        { status: 403 }
      );
    }
    
    // 3. データ取得処理
    // ...
    
  } catch (error) {
    return handleApiError(error);
  }
}
```

### パターン3: API での権限チェック（Owner権限）
```typescript
// app/api/relationships/[id]/route.ts

import { NextRequest, NextResponse } from 'next/server';
import { verifyAuth, isOwner } from '@/lib/api/auth';

export async function DELETE(
  req: NextRequest,
  { params }: { params: { id: string } }
) {
  try {
    // 1. 認証
    const { uid, workspaceId } = await verifyAuth(req);
    
    // 2. Owner権限チェック（DELETE操作）
    if (!await isOwner(uid, workspaceId)) {
      return NextResponse.json(
        { error: 'OWNER_ONLY', message: 'この操作はOwnerのみ実行できます' },
        { status: 403 }
      );
    }
    
    // 3. 削除処理
    await admin.firestore()
      .doc(`workspaces/${workspaceId}/relationships/${params.id}`)
      .delete();
    
    return NextResponse.json({ success: true });
    
  } catch (error) {
    return handleApiError(error);
  }
}
```

### パターン4: フロントエンドでの表示制御
```typescript
// components/RelationshipCard.tsx

import { useAuth } from '@/hooks/useAuth';

export function RelationshipCard({ relationship }: Props) {
  const { user } = useAuth();
  
  // ✅ フロントエンドでの権限チェック（表示制御用）
  const canDelete = user?.role === 'owner';
  const canEdit = user?.role === 'owner' || user?.role === 'member';
  
  return (
    <div className="card">
      <h3>{relationship.type}</h3>
      <p>{relationship.memo}</p>
      
      <div className="actions">
        {/* 編集ボタンは全員に表示 */}
        {canEdit && (
          <button onClick={handleEdit}>編集</button>
        )}
        
        {/* 削除ボタンはOwnerのみ表示 */}
        {canDelete && (
          <button onClick={handleDelete}>削除</button>
        )}
      </div>
    </div>
  );
}
```

### パターン5: カスタムフック（権限チェック）
```typescript
// hooks/usePermissions.ts

import { useAuth } from './useAuth';

export function usePermissions() {
  const { user } = useAuth();
  
  return {
    // 閲覧権限
    canView: user?.role === 'owner' || user?.role === 'member',
    
    // 作成・編集権限
    canEdit: user?.role === 'owner' || user?.role === 'member',
    
    // 削除権限
    canDelete: user?.role === 'owner',
    
    // ワークスペース管理権限
    canManageWorkspace: user?.role === 'owner',
    
    // メンバー管理権限
    canManageMembers: user?.role === 'owner',
    
    // ロール
    role: user?.role,
    isOwner: user?.role === 'owner',
    isMember: user?.role === 'member',
  };
}

// 使用例
function SomeComponent() {
  const { canDelete, canManageMembers } = usePermissions();
  
  return (
    <div>
      {canDelete && <button>削除</button>}
      {canManageMembers && <button>メンバー管理</button>}
    </div>
  );
}
```

---

## ワークスペース管理

### Owner の責務

#### 1. ワークスペース作成
```typescript
// lib/api/workspace/create.ts

export async function createWorkspace(req: NextApiRequest, res: NextApiResponse) {
  try {
    const { uid } = await verifyAuth(req);
    const { name, companyName } = req.body;
    
    // 1. ワークスペース作成
    const workspaceRef = admin.firestore().collection('workspaces').doc();
    const workspaceId = workspaceRef.id;
    
    await admin.firestore().runTransaction(async (transaction) => {
      // ワークスペース作成
      transaction.set(workspaceRef, {
        name,
        companyName,
        createdBy: uid,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp()
      });
      
      // 作成者をOwnerとして追加
      transaction.set(
        admin.firestore().doc(`workspaces/${workspaceId}/members/${uid}`),
        {
          uid,
          role: 'owner',
          joinedAt: admin.firestore.FieldValue.serverTimestamp()
        }
      );
    });
    
    // 2. Custom Claims 設定
    await admin.auth().setCustomUserClaims(uid, { workspaceId });
    
    return res.status(201).json({ workspaceId });
  } catch (error) {
    return handleApiError(res, error);
  }
}
```

#### 2. メンバー招待
```typescript
// lib/api/workspace/invite.ts

export async function inviteMember(req: NextApiRequest, res: NextApiResponse) {
  try {
    const { uid, workspaceId } = await verifyAuth(req);
    
    // Owner権限チェック
    if (!await isOwner(uid, workspaceId)) {
      return res.status(403).json({ error: 'OWNER_ONLY' });
    }
    
    const { email, role = 'member' } = req.body;
    
    // role は owner または member のみ
    if (!['owner', 'member'].includes(role)) {
      return res.status(400).json({ error: 'INVALID_ROLE' });
    }
    
    // 招待処理
    const invitedUser = await admin.auth().getUserByEmail(email);
    const invitedUid = invitedUser.uid;
    
    // メンバーとして追加
    await admin.firestore()
      .doc(`workspaces/${workspaceId}/members/${invitedUid}`)
      .set({
        uid: invitedUid,
        email,
        role,
        invitedBy: uid,
        joinedAt: admin.firestore.FieldValue.serverTimestamp()
      });
    
    // Custom Claims 設定
    await admin.auth().setCustomUserClaims(invitedUid, { workspaceId });
    
    return res.status(200).json({ message: 'メンバーを招待しました' });
  } catch (error) {
    return handleApiError(res, error);
  }
}
```

#### 3. メンバー削除
```typescript
// lib/api/workspace/remove-member.ts

export async function removeMember(req: NextApiRequest, res: NextApiResponse) {
  try {
    const { uid, workspaceId } = await verifyAuth(req);
    
    // Owner権限チェック
    if (!await isOwner(uid, workspaceId)) {
      return res.status(403).json({ error: 'OWNER_ONLY' });
    }
    
    const { targetUid } = req.body;
    
    // 自分自身は削除できない
    if (targetUid === uid) {
      return res.status(400).json({ error: 'CANNOT_REMOVE_SELF' });
    }
    
    // 対象ユーザーのロール確認
    const targetRole = await getUserRole(targetUid, workspaceId);
    
    // Ownerが1人しかいない場合、削除不可
    if (targetRole === 'owner') {
      const ownersSnapshot = await admin.firestore()
        .collection(`workspaces/${workspaceId}/members`)
        .where('role', '==', 'owner')
        .get();
      
      if (ownersSnapshot.size <= 1) {
        return res.status(400).json({
          error: 'LAST_OWNER',
          message: 'Ownerは最低1人必要です'
        });
      }
    }
    
    // メンバー削除
    await admin.firestore()
      .doc(`workspaces/${workspaceId}/members/${targetUid}`)
      .delete();
    
    // Custom Claims 削除
    await admin.auth().setCustomUserClaims(targetUid, { workspaceId: null });
    
    return res.status(200).json({ message: 'メンバーを削除しました' });
  } catch (error) {
    return handleApiError(res, error);
  }
}
```

#### 4. ロール変更
```typescript
// lib/api/workspace/change-role.ts

export async function changeRole(req: NextApiRequest, res: NextApiResponse) {
  try {
    const { uid, workspaceId } = await verifyAuth(req);
    
    // Owner権限チェック
    if (!await isOwner(uid, workspaceId)) {
      return res.status(403).json({ error: 'OWNER_ONLY' });
    }
    
    const { targetUid, newRole } = req.body;
    
    // バリデーション
    if (!['owner', 'member'].includes(newRole)) {
      return res.status(400).json({ error: 'INVALID_ROLE' });
    }
    
    // 自分自身のロールは変更できない（最後のOwnerを防ぐため）
    if (targetUid === uid) {
      return res.status(400).json({ error: 'CANNOT_CHANGE_OWN_ROLE' });
    }
    
    // Owner → Member に変更する場合、Ownerが1人しかいないか確認
    const currentRole = await getUserRole(targetUid, workspaceId);
    if (currentRole === 'owner' && newRole === 'member') {
      const ownersSnapshot = await admin.firestore()
        .collection(`workspaces/${workspaceId}/members`)
        .where('role', '==', 'owner')
        .get();
      
      if (ownersSnapshot.size <= 1) {
        return res.status(400).json({
          error: 'LAST_OWNER',
          message: 'Ownerは最低1人必要です'
        });
      }
    }
    
    // ロール変更
    await admin.firestore()
      .doc(`workspaces/${workspaceId}/members/${targetUid}`)
      .update({
        role: newRole,
        updatedAt: admin.firestore.FieldValue.serverTimestamp()
      });
    
    return res.status(200).json({ message: 'ロールを変更しました' });
  } catch (error) {
    return handleApiError(res, error);
  }
}
```

---

## よくある質問

### Q1: Memberが自分で作成したデータだけ削除できるようにしたい

**A**: 現在の設計では「削除はOwnerのみ」としていますが、必要であれば以下のように実装できます：
```typescript
export async function DELETE(req: NextRequest, { params }: { params: { id: string } }) {
  const { uid, workspaceId } = await verifyAuth(req);
  
  // データの作成者を取得
  const doc = await admin.firestore()
    .doc(`workspaces/${workspaceId}/relationships/${params.id}`)
    .get();
  
  const createdBy = doc.get('createdBy');
  
  // Owner または 作成者本人のみ削除可能
  const isOwnerUser = await isOwner(uid, workspaceId);
  const isCreator = createdBy === uid;
  
  if (!isOwnerUser && !isCreator) {
    return NextResponse.json({ error: 'FORBIDDEN' }, { status: 403 });
  }
  
  // 削除処理
  await doc.ref.delete();
  return NextResponse.json({ success: true });
}
```

---

### Q2: 複数のOwnerを設定したい

**A**: 現在の設計で既に可能です。複数人をOwnerロールにすることができます：
```typescript
// Owner A が Owner B を招待
await inviteMember({ email: 'ownerB@example.com', role: 'owner' });

// Owner A が Member を Owner に昇格
await changeRole({ targetUid: 'member123', newRole: 'owner' });
```

---

### Q3: Ownerが0人にならないようにするには？

**A**: メンバー削除・ロール変更時に必ずチェックを入れます（上記の実装例参照）：
```typescript
// Ownerの人数を確認
const ownersSnapshot = await admin.firestore()
  .collection(`workspaces/${workspaceId}/members`)
  .where('role', '==', 'owner')
  .get();

if (ownersSnapshot.size <= 1) {
  throw new Error('LAST_OWNER');
}
```

---

### Q4: 将来的にロールを増やす場合は？

**A**: 型定義を拡張するだけでOKです：
```typescript
// 現在
type UserRole = 'owner' | 'member';

// 将来（例: manager を追加）
type UserRole = 'owner' | 'manager' | 'member';

// 権限マトリクスを更新
export const PERMISSIONS = {
  owner: { canDelete: true, canManageMembers: true },
  manager: { canDelete: true, canManageMembers: false },
  member: { canDelete: false, canManageMembers: false },
};
```

---

## チェックリスト

### API実装時の権限チェックリスト

- [ ] GET/POST/PUT 操作で `isMember()` をチェックしている
- [ ] DELETE 操作で `isOwner()` をチェックしている
- [ ] ワークスペース設定変更で `isOwner()` をチェックしている
- [ ] メンバー管理操作で `isOwner()` をチェックしている
- [ ] エラーレスポンスが適切（403 FORBIDDEN等）
- [ ] フロントエンドでも表示制御を実装している

### ワークスペース管理の実装チェックリスト

- [ ] ワークスペース作成時に作成者をOwnerとして登録している
- [ ] メンバー招待時に適切なロールを設定している
- [ ] メンバー削除時にOwnerが0人にならないようチェックしている
- [ ] ロール変更時にOwnerが0人にならないようチェックしている
- [ ] Custom Claims を適切に設定・更新している

---

## まとめ

### 権限体系のポイント

| ポイント | 内容 |
|---------|------|
| **シンプル** | Owner/Member の2段階のみ |
| **明確** | 削除・設定変更はOwnerのみ |
| **安全** | Ownerは最低1人必須 |
| **拡張性** | 将来的なロール追加も容易 |

### 次のステップ

権限体系を理解したら、次は具体的なAPI実装方法を学びましょう：
- [04-api-implementation.md](04-api-implementation.md) - API実装パターン詳細
- [06-firestore-security.md](06-firestore-security.md) - Firestoreセキュリティルール

