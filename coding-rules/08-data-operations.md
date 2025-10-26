# データ操作

**最終更新**: 2025年10月26日

このドキュメントでは、トランザクション、ページネーション、削除処理などのデータ操作パターンを説明します。

---

## 📋 目次

1. [トランザクション処理](#トランザクション処理)
2. [ページネーション](#ページネーション)
3. [削除処理](#削除処理)
4. [バッチ処理](#バッチ処理)

---

## トランザクション処理

### 使用が必須のケース
```
✅ トランザクションが必要
- 複数ドキュメントの同時更新
- カウンターの増減
- 整合性が重要な操作

❌ トランザクション不要
- 単一ドキュメントの更新
- 読み取りのみの操作
```

### 実装例
```typescript
// 案件作成 + 名刺の案件数を増やす

await admin.firestore().runTransaction(async (transaction) => {
  const cardRef = admin.firestore()
    .doc(`workspaces/${workspaceId}/businessCards/${cardId}`);
  
  const dealRef = admin.firestore()
    .collection(`workspaces/${workspaceId}/deals`)
    .doc();
  
  // 1. 現在の値を読み取り
  const cardDoc = await transaction.get(cardRef);
  const currentCount = cardDoc.get('dealCount') || 0;
  
  // 2. 更新を予約
  transaction.update(cardRef, { dealCount: currentCount + 1 });
  transaction.set(dealRef, {
    businessCardId: cardId,
    ...dealData,
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
  });
});
```

---

## ページネーション

### カーソルベースのページネーション
```typescript
// app/api/relationships/route.ts

export async function GET(req: NextRequest) {
  const { searchParams } = new URL(req.url);
  const limit = parseInt(searchParams.get('limit') || '20');
  const lastDocId = searchParams.get('lastDocId');
  
  // クエリ構築
  let query = admin.firestore()
    .collection(`workspaces/${workspaceId}/relationships`)
    .orderBy('createdAt', 'desc')
    .limit(limit);
  
  // カーソル設定
  if (lastDocId) {
    const lastDoc = await admin.firestore()
      .doc(`workspaces/${workspaceId}/relationships/${lastDocId}`)
      .get();
    
    if (lastDoc.exists) {
      query = query.startAfter(lastDoc);
    }
  }
  
  const snapshot = await query.get();
  
  return NextResponse.json({
    data: snapshot.docs.map(doc => ({ id: doc.id, ...doc.data() })),
    meta: {
      hasMore: snapshot.docs.length === limit,
      lastDocId: snapshot.docs[snapshot.docs.length - 1]?.id,
    },
  });
}
```

### フロントエンドでの使用
```typescript
const [items, setItems] = useState([]);
const [lastDocId, setLastDocId] = useState<string | null>(null);
const [hasMore, setHasMore] = useState(true);

const loadMore = async () => {
  const url = lastDocId
    ? `/api/relationships?lastDocId=${lastDocId}&limit=20`
    : `/api/relationships?limit=20`;
  
  const result = await fetchApi(url);
  
  setItems([...items, ...result.data]);
  setLastDocId(result.meta.lastDocId);
  setHasMore(result.meta.hasMore);
};

return (
  <div>
    {items.map(item => <Item key={item.id} {...item} />)}
    {hasMore && <button onClick={loadMore}>もっと見る</button>}
  </div>
);
```

---

## 削除処理

### 論理削除 vs 物理削除

| 方式 | 使用場面 | メリット | デメリット |
|------|---------|---------|----------|
| **論理削除** | 重要データ、復元可能性必要 | 復元可能、履歴保持 | ストレージ消費 |
| **物理削除** | 個人情報、容量削減必要 | ストレージ節約 | 復元不可 |

### 論理削除の実装
```typescript
// 削除フラグを立てる
await admin.firestore()
  .doc(`workspaces/${workspaceId}/relationships/${id}`)
  .update({
    isDeleted: true,
    deletedAt: admin.firestore.FieldValue.serverTimestamp(),
    deletedBy: uid,
  });

// 取得時に除外
const query = admin.firestore()
  .collection(`workspaces/${workspaceId}/relationships`)
  .where('isDeleted', '!=', true); // 論理削除されたものを除外
```

### 物理削除の実装
```typescript
// ドキュメントを完全削除
await admin.firestore()
  .doc(`workspaces/${workspaceId}/relationships/${id}`)
  .delete();
```

### サブコレクションごと削除
```typescript
// 再帰的に削除（注意: コストが高い）
async function deleteWorkspaceRecursively(workspaceId: string) {
  const batch = admin.firestore().batch();
  
  // メンバー削除
  const members = await admin.firestore()
    .collection(`workspaces/${workspaceId}/members`)
    .get();
  members.docs.forEach(doc => batch.delete(doc.ref));
  
  // 名刺削除
  const cards = await admin.firestore()
    .collection(`workspaces/${workspaceId}/businessCards`)
    .get();
  cards.docs.forEach(doc => batch.delete(doc.ref));
  
  // ワークスペース削除
  batch.delete(admin.firestore().doc(`workspaces/${workspaceId}`));
  
  await batch.commit();
}
```

---

## バッチ処理

### バッチ書き込み
```typescript
// 複数ドキュメントを一括作成・更新・削除
const batch = admin.firestore().batch();

// 最大500件まで
items.forEach(item => {
  const ref = admin.firestore()
    .collection(`workspaces/${workspaceId}/items`)
    .doc();
  batch.set(ref, item);
});

await batch.commit();
```

### 注意事項
```
⚠️ バッチの制限
- 最大500件まで
- トランザクションと併用不可
- 一部失敗時は全体がロールバック
```

---

## データ取得の最適化

### インデックス作成
```
Firestore Console → インデックス → 複合インデックス作成
または、自動提案に従う
```

### 取得件数の制限
```typescript
// ❌ 悪い例: 全件取得
const snapshot = await collection.get(); // 10000件取得

// ✅ 良い例: limit使用
const snapshot = await collection.limit(100).get(); // 100件まで
```

### キャッシュの活用
```typescript
// キャッシュを優先
const snapshot = await docRef.get({ source: 'cache' });

// サーバーを優先
const snapshot = await docRef.get({ source: 'server' });
```

---

## チェックリスト

### トランザクション

- [ ] 整合性が必要な操作でトランザクション使用
- [ ] 読み取りを先に実行
- [ ] 書き込みを後に実行

### ページネーション

- [ ] limit を設定（最大100件推奨）
- [ ] カーソルベースで実装
- [ ] hasMore フラグを返す

### 削除

- [ ] 重要データは論理削除
- [ ] 個人情報は物理削除
- [ ] Owner権限チェック実施

---

## 次のステップ

- [04-api-implementation.md](04-api-implementation.md) - API実装
- [06-firestore-security.md](06-firestore-security.md) - セキュリティルール

