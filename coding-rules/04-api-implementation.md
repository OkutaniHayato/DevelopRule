# API実装ガイド

**最終更新**: 2025年10月26日

このドキュメントでは、API実装の基本原則とパターンを説明します。詳細なコード例は `docs/examples/api/` を参照してください。

---

## 📋 このドキュメントの読み方

| やりたいこと | 読む場所 |
|------------|---------|
| **基本を理解したい** | [基本フロー](#基本フロー) |
| **GET API実装** | [GET パターン](#get-パターン) + `examples/api/get-list.ts` |
| **POST API実装** | [POST パターン](#post-パターン) + `examples/api/create-resource.ts` |
| **DELETE API実装** | [DELETE パターン](#delete-パターン) + `examples/api/delete-resource.ts` |
| **完全な実装例** | `examples/api/relationships/route.ts` |

---

## 基本フロー

すべてのAPIエンドポイントは、この順序で実装します：
```typescript
export async function HANDLER(req: NextRequest) {
  try {
    // 1. 認証
    const { uid, workspaceId } = await verifyAuth(req);
    
    // 2. 権限チェック
    if (!await isMember(uid, workspaceId)) {
      return NextResponse.json({ error: 'NOT_MEMBER' }, { status: 403 });
    }
    
    // 3. バリデーション（POST/PUTのみ）
    const body = await req.json();
    const validationResult = schema.safeParse(body);
    if (!validationResult.success) {
      return NextResponse.json({ error: 'INVALID_INPUT' }, { status: 400 });
    }
    
    // 4. 処理実行
    const result = await executeBusinessLogic();
    
    // 5. レスポンス
    return NextResponse.json({ data: result, success: true });
    
  } catch (error) {
    return handleApiError(error);
  }
}
```

---

## 権限チェック早見表

| HTTPメソッド | 操作 | 権限チェック |
|-------------|------|------------|
| **GET** | 閲覧 | `isMember(uid, workspaceId)` |
| **POST** | 作成 | `isMember(uid, workspaceId)` |
| **PUT** | 更新 | `isMember(uid, workspaceId)` |
| **DELETE** | 削除 | `isOwner(uid, workspaceId)` ⚠️ |

---

## エンドポイント命名規則
```
✅ 良い例
GET    /api/relationships          # 一覧取得
POST   /api/relationships          # 作成
GET    /api/relationships/{id}     # 詳細取得
PUT    /api/relationships/{id}     # 更新
DELETE /api/relationships/{id}     # 削除

❌ 悪い例
GET    /api/getRelationships       # 動詞を使わない
POST   /api/relationship           # 単数形にしない
DELETE /api/relationships-delete   # メソッドで操作を表現
```

---

## レスポンス形式

### 成功レスポンス
```typescript
// 一覧取得
{
  "data": [...],
  "success": true,
  "meta": {
    "total": 100,
    "hasMore": true
  }
}

// 作成・更新・削除
{
  "data": { "id": "xxx" },  // 作成時のみ
  "success": true,
  "message": "作成しました"
}
```

### エラーレスポンス
```typescript
{
  "error": "OWNER_ONLY",              // エラーコード
  "message": "Ownerのみ実行できます",  // ユーザー向け
  "statusCode": 403
}
```

---

## GET パターン
```typescript
// app/api/relationships/route.ts

export async function GET(req: NextRequest) {
  try {
    const { uid, workspaceId } = await verifyAuth(req);
    
    if (!await isMember(uid, workspaceId)) {
      return NextResponse.json({ error: 'NOT_MEMBER' }, { status: 403 });
    }
    
    // クエリパラメータ取得
    const { searchParams } = new URL(req.url);
    const limit = parseInt(searchParams.get('limit') || '20');
    
    // Firestore取得
    const snapshot = await admin.firestore()
      .collection(`workspaces/${workspaceId}/relationships`)
      .limit(limit)
      .get();
    
    const data = snapshot.docs.map(doc => ({ id: doc.id, ...doc.data() }));
    
    return NextResponse.json({ data, success: true });
    
  } catch (error) {
    return handleApiError(error);
  }
}
```

**詳細**: `docs/examples/api/get-list.ts`

---

## POST パターン
```typescript
export async function POST(req: NextRequest) {
  try {
    const { uid, workspaceId } = await verifyAuth(req);
    
    if (!await isMember(uid, workspaceId)) {
      return NextResponse.json({ error: 'NOT_MEMBER' }, { status: 403 });
    }
    
    const body = await req.json();
    
    // workspaceId一致確認
    validateWorkspaceId(body.workspaceId, workspaceId);
    
    // バリデーション
    const result = schema.safeParse(body);
    if (!result.success) {
      return NextResponse.json(
        { error: 'INVALID_INPUT', details: result.error.errors },
        { status: 400 }
      );
    }
    
    // Firestore作成
    const docRef = await admin.firestore()
      .collection(`workspaces/${workspaceId}/relationships`)
      .add({
        ...result.data,
        createdBy: uid,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
      });
    
    return NextResponse.json(
      { data: { id: docRef.id }, success: true },
      { status: 201 }
    );
    
  } catch (error) {
    return handleApiError(error);
  }
}
```

**詳細**: `docs/examples/api/create-resource.ts`

---

## PUT パターン
```typescript
export async function PUT(
  req: NextRequest,
  { params }: { params: { id: string } }
) {
  try {
    const { uid, workspaceId } = await verifyAuth(req);
    
    if (!await isMember(uid, workspaceId)) {
      return NextResponse.json({ error: 'NOT_MEMBER' }, { status: 403 });
    }
    
    const body = await req.json();
    const result = schema.partial().safeParse(body);
    
    if (!result.success) {
      return NextResponse.json({ error: 'INVALID_INPUT' }, { status: 400 });
    }
    
    const docRef = admin.firestore()
      .doc(`workspaces/${workspaceId}/relationships/${params.id}`);
    
    const doc = await docRef.get();
    if (!doc.exists) {
      return NextResponse.json({ error: 'NOT_FOUND' }, { status: 404 });
    }
    
    await docRef.update({
      ...result.data,
      updatedBy: uid,
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });
    
    return NextResponse.json({ success: true, message: '更新しました' });
    
  } catch (error) {
    return handleApiError(error);
  }
}
```

**詳細**: `docs/examples/api/update-resource.ts`

---

## DELETE パターン
```typescript
export async function DELETE(
  req: NextRequest,
  { params }: { params: { id: string } }
) {
  try {
    const { uid, workspaceId } = await verifyAuth(req);
    
    // ⚠️ Owner権限チェック（重要）
    if (!await isOwner(uid, workspaceId)) {
      return NextResponse.json({ error: 'OWNER_ONLY' }, { status: 403 });
    }
    
    const docRef = admin.firestore()
      .doc(`workspaces/${workspaceId}/relationships/${params.id}`);
    
    const doc = await docRef.get();
    if (!doc.exists) {
      return NextResponse.json({ error: 'NOT_FOUND' }, { status: 404 });
    }
    
    await docRef.delete();
    
    return NextResponse.json({ success: true, message: '削除しました' });
    
  } catch (error) {
    return handleApiError(error);
  }
}
```

**詳細**: `docs/examples/api/delete-resource.ts`

---

## HTTPステータスコード

| コード | 使用場面 |
|-------|---------|
| **200** | 成功（GET, PUT, DELETE） |
| **201** | 作成成功（POST） |
| **400** | バリデーションエラー |
| **401** | 認証エラー |
| **403** | 権限エラー |
| **404** | リソースが存在しない |
| **500** | サーバーエラー |

---

## よくあるエラーと対処法

### エラー: `WORKSPACE_MISMATCH`
```typescript
// 原因: リクエストボディのworkspaceIdが一致しない
const body = await req.json();
validateWorkspaceId(body.workspaceId, workspaceId); // これを追加
```

### エラー: `NOT_FOUND`
```typescript
// 原因: ドキュメント存在確認を忘れている
const doc = await docRef.get();
if (!doc.exists) {
  return NextResponse.json({ error: 'NOT_FOUND' }, { status: 404 });
}
```

### エラー: Member が削除できてしまう
```typescript
// 原因: isOwner()チェックを忘れている
// DELETE操作は必ず isOwner() を使う
if (!await isOwner(uid, workspaceId)) {
  return NextResponse.json({ error: 'OWNER_ONLY' }, { status: 403 });
}
```

---

## チェックリスト

### すべてのAPIで必須

- [ ] `verifyAuth()` を呼び出している
- [ ] 権限チェック（`isMember()` or `isOwner()`）をしている
- [ ] `try-catch` でエラーハンドリングしている
- [ ] `handleApiError()` を使っている

### POST/PUT で必須

- [ ] `validateWorkspaceId()` を呼び出している
- [ ] バリデーション（Zod等）を実装している
- [ ] `createdBy`, `createdAt` を記録している（POST）
- [ ] `updatedBy`, `updatedAt` を記録している（PUT）

### GET/PUT/DELETE で必須

- [ ] ドキュメントの存在確認をしている
- [ ] 存在しない場合は 404 を返している

### DELETE で必須

- [ ] `isOwner()` で権限チェックしている
- [ ] Member では削除できないことを確認している

---

## 完全な実装例

実際に動くコード例は以下を参照してください：

- `docs/examples/api/relationships/route.ts` - 完全な実装例
- `docs/examples/api/auth-middleware.ts` - 認証ミドルウェア
- `docs/examples/api/error-handler.ts` - エラーハンドリング

---

## まとめ

### 実装の3ステップ
```
1. verifyAuth() + 権限チェック
2. バリデーション（POST/PUT）
3. Firestore操作 + レスポンス
```

### 絶対に忘れてはいけないこと

- ✅ すべてのAPIで `verifyAuth()`
- ✅ DELETE は `isOwner()` のみ
- ✅ POST/PUT は `validateWorkspaceId()`

### 次のステップ

- [05-frontend-implementation.md](05-frontend-implementation.md) - フロントエンド実装
- [07-validation.md](07-validation.md) - バリデーション詳細
- [09-error-handling.md](09-error-handling.md) - エラーハンドリング詳細


