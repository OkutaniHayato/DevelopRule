# フロントエンド実装ガイド

**最終更新**: 2025年10月26日

このドキュメントでは、フロントエンド実装の基本原則とパターンを説明します。詳細なコード例は `docs/examples/frontend/` を参照してください。

---

## 📋 このドキュメントの読み方

| やりたいこと | 読む場所 |
|------------|---------|
| **基本を理解したい** | [基本原則](#基本原則) |
| **API呼び出し** | [API呼び出しパターン](#api呼び出しパターン) |
| **一覧表示** | [一覧表示パターン](#一覧表示パターン) + `examples/frontend/fetch-list.tsx` |
| **作成フォーム** | [作成パターン](#作成パターン) + `examples/frontend/create-form.tsx` |
| **削除ボタン** | [削除パターン](#削除パターン) + `examples/frontend/delete-button.tsx` |
| **権限による表示制御** | [権限チェック](#権限チェック) |

---

## 基本原則

### フロントエンドの責任範囲
```
✅ フロントエンドがやること
- UI表示・レンダリング
- ユーザー操作の受付
- 状態管理（useState等）
- 初期バリデーション（UX改善用）
- 権限による表示制御

❌ フロントエンドがやらないこと
- Firestoreへの直接アクセス
- 権限チェック（実処理）
- ビジネスロジック
- 最終的なバリデーション
```

### 絶対に守るルール
```typescript
// ❌ 絶対NG: Firestoreへの直接アクセス
import { doc, setDoc } from 'firebase/firestore';
await setDoc(doc(db, 'cards', id), data);

// ✅ 必ずAPI経由
await fetchApi('/api/cards', {
  method: 'POST',
  body: JSON.stringify(data)
});
```

---

## API呼び出しパターン

### API呼び出しユーティリティ
```typescript
// lib/api-client.ts

import { auth } from '@/lib/firebase';

export async function fetchApi<T>(
  url: string,
  options: RequestInit = {}
): Promise<T> {
  // 1. ID Token取得
  const user = auth.currentUser;
  if (!user) {
    throw new Error('ログインが必要です');
  }
  
  const token = await user.getIdToken();
  
  // 2. API呼び出し
  const response = await fetch(url, {
    ...options,
    headers: {
      'Content-Type': 'application/json',
      'Authorization': `Bearer ${token}`,
      ...options.headers,
    },
  });
  
  // 3. エラーハンドリング
  if (!response.ok) {
    const errorData = await response.json().catch(() => ({}));
    throw new Error(errorData.message || 'エラーが発生しました');
  }
  
  return response.json();
}
```

**詳細**: `docs/examples/frontend/api-client.ts`

---

## 一覧表示パターン
```typescript
// components/RelationshipList.tsx

import { useEffect, useState } from 'react';
import { fetchApi } from '@/lib/api-client';

interface Relationship {
  id: string;
  type: string;
  memo: string;
  date: string;
}

export function RelationshipList({ businessCardId }: { businessCardId: string }) {
  const [relationships, setRelationships] = useState<Relationship[]>([]);
  const [isLoading, setIsLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  
  useEffect(() => {
    const loadData = async () => {
      try {
        setIsLoading(true);
        const data = await fetchApi<{ data: Relationship[] }>(
          `/api/relationships?businessCardId=${businessCardId}`
        );
        setRelationships(data.data);
      } catch (err) {
        setError(err instanceof Error ? err.message : 'エラーが発生しました');
      } finally {
        setIsLoading(false);
      }
    };
    
    loadData();
  }, [businessCardId]);
  
  if (isLoading) return <div>読み込み中...</div>;
  if (error) return <div>エラー: {error}</div>;
  
  return (
    <div>
      {relationships.map(rel => (
        <div key={rel.id}>
          <h3>{rel.type}</h3>
          <p>{rel.memo}</p>
        </div>
      ))}
    </div>
  );
}
```

**詳細**: `docs/examples/frontend/fetch-list.tsx`

---

## 作成パターン
```typescript
// components/RelationshipForm.tsx

import { useState } from 'react';
import { fetchApi } from '@/lib/api-client';
import { useWorkspace } from '@/hooks/useWorkspace';

export function RelationshipForm({ businessCardId, onSuccess }: Props) {
  const { workspaceId } = useWorkspace();
  const [formData, setFormData] = useState({
    type: 'meeting',
    memo: '',
    date: ''
  });
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [error, setError] = useState<string | null>(null);
  
  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    
    // フロント側の初期バリデーション（UX用）
    if (!formData.memo.trim()) {
      setError('メモを入力してください');
      return;
    }
    
    setIsSubmitting(true);
    setError(null);
    
    try {
      await fetchApi('/api/relationships', {
        method: 'POST',
        body: JSON.stringify({
          workspaceId,
          businessCardId,
          ...formData
        })
      });
      
      onSuccess(); // 成功時のコールバック
    } catch (err) {
      setError(err instanceof Error ? err.message : 'エラーが発生しました');
    } finally {
      setIsSubmitting(false);
    }
  };
  
  return (
    <form onSubmit={handleSubmit}>
      <select
        value={formData.type}
        onChange={(e) => setFormData({ ...formData, type: e.target.value })}
      >
        <option value="meeting">商談</option>
        <option value="call">架電</option>
        <option value="email">メール</option>
      </select>
      
      <textarea
        value={formData.memo}
        onChange={(e) => setFormData({ ...formData, memo: e.target.value })}
        placeholder="メモを入力"
      />
      
      <input
        type="datetime-local"
        value={formData.date}
        onChange={(e) => setFormData({ ...formData, date: e.target.value })}
      />
      
      {error && <p className="error">{error}</p>}
      
      <button type="submit" disabled={isSubmitting}>
        {isSubmitting ? '保存中...' : '保存'}
      </button>
    </form>
  );
}
```

**詳細**: `docs/examples/frontend/create-form.tsx`

---

## 削除パターン
```typescript
// components/RelationshipCard.tsx

import { useState } from 'react';
import { fetchApi } from '@/lib/api-client';
import { usePermissions } from '@/hooks/usePermissions';

export function RelationshipCard({ relationship }: { relationship: Relationship }) {
  const { canDelete } = usePermissions();
  const [isDeleting, setIsDeleting] = useState(false);
  
  const handleDelete = async () => {
    if (!confirm('本当に削除しますか？')) return;
    
    setIsDeleting(true);
    
    try {
      await fetchApi(`/api/relationships/${relationship.id}`, {
        method: 'DELETE'
      });
      
      // 削除成功後の処理（リスト再取得など）
    } catch (err) {
      alert(err instanceof Error ? err.message : '削除に失敗しました');
    } finally {
      setIsDeleting(false);
    }
  };
  
  return (
    <div className="card">
      <h3>{relationship.type}</h3>
      <p>{relationship.memo}</p>
      
      {/* Ownerのみ削除ボタンを表示 */}
      {canDelete && (
        <button onClick={handleDelete} disabled={isDeleting}>
          {isDeleting ? '削除中...' : '削除'}
        </button>
      )}
    </div>
  );
}
```

**詳細**: `docs/examples/frontend/delete-button.tsx`

---

## 権限チェック

### カスタムフック
```typescript
// hooks/usePermissions.ts

import { useAuth } from './useAuth';

export function usePermissions() {
  const { user } = useAuth();
  
  return {
    // 閲覧・編集権限
    canEdit: user?.role === 'owner' || user?.role === 'member',
    
    // 削除権限
    canDelete: user?.role === 'owner',
    
    // ワークスペース管理権限
    canManageWorkspace: user?.role === 'owner',
    
    // メンバー管理権限
    canManageMembers: user?.role === 'owner',
    
    // ロール
    isOwner: user?.role === 'owner',
    isMember: user?.role === 'member',
  };
}
```

### 使用例
```typescript
function SomeComponent() {
  const { canDelete, canManageMembers, isOwner } = usePermissions();
  
  return (
    <div>
      {/* 削除ボタンはOwnerのみ */}
      {canDelete && <button>削除</button>}
      
      {/* メンバー管理はOwnerのみ */}
      {canManageMembers && <button>メンバー管理</button>}
      
      {/* Ownerバッジ表示 */}
      {isOwner && <span className="badge">Owner</span>}
    </div>
  );
}
```

**重要**: フロントの権限チェックは**表示制御のみ**。実際の権限チェックはバックエンドで必須。

---

## 状態管理パターン

### ローディング・エラー状態
```typescript
const [data, setData] = useState<T[]>([]);
const [isLoading, setIsLoading] = useState(true);
const [error, setError] = useState<string | null>(null);

// 必ずこの3つをセットで管理
useEffect(() => {
  const loadData = async () => {
    try {
      setIsLoading(true);
      setError(null);
      const result = await fetchApi(...);
      setData(result.data);
    } catch (err) {
      setError(err.message);
    } finally {
      setIsLoading(false);
    }
  };
  
  loadData();
}, [dependencies]);
```

### 楽観的UI更新
```typescript
const handleDelete = async (id: string) => {
  // 1. UIを先に更新（楽観的更新）
  setItems(items.filter(item => item.id !== id));
  
  try {
    // 2. APIを呼び出し
    await fetchApi(`/api/items/${id}`, { method: 'DELETE' });
  } catch (err) {
    // 3. 失敗したら元に戻す
    alert('削除に失敗しました');
    // データを再取得
    loadData();
  }
};
```

---

## バリデーション

### フロント側のバリデーション（UX用）
```typescript
// ✅ フロント: 即座にフィードバック
const validateEmail = (email: string) => {
  if (!email.includes('@')) {
    setError('有効なメールアドレスを入力してください');
    return false;
  }
  return true;
};

const handleSubmit = async () => {
  // フロントで初期チェック
  if (!validateEmail(formData.email)) {
    return; // 送信しない
  }
  
  // APIを呼び出す（バックエンドで最終チェック）
  await fetchApi('/api/...', { ... });
};
```

**重要**: フロントのバリデーションはUX改善のため。セキュリティ的な検証はバックエンドで必須。

---

## よくあるパターン

### パターン1: データ再取得
```typescript
// 作成・更新・削除後にリストを再取得
const refreshData = async () => {
  const result = await fetchApi('/api/relationships');
  setRelationships(result.data);
};

const handleCreate = async () => {
  await fetchApi('/api/relationships', { method: 'POST', ... });
  await refreshData(); // 再取得
};
```

### パターン2: モーダルでの作成
```typescript
const [isModalOpen, setIsModalOpen] = useState(false);

const handleSuccess = () => {
  setIsModalOpen(false);  // モーダルを閉じる
  refreshData();          // データ再取得
};

return (
  <>
    <button onClick={() => setIsModalOpen(true)}>新規作成</button>
    
    {isModalOpen && (
      <Modal>
        <RelationshipForm onSuccess={handleSuccess} />
      </Modal>
    )}
  </>
);
```

### パターン3: ページネーション
```typescript
const [relationships, setRelationships] = useState([]);
const [hasMore, setHasMore] = useState(true);
const [lastDocId, setLastDocId] = useState<string | null>(null);

const loadMore = async () => {
  const url = lastDocId 
    ? `/api/relationships?lastDocId=${lastDocId}`
    : `/api/relationships`;
  
  const result = await fetchApi(url);
  
  setRelationships([...relationships, ...result.data]);
  setHasMore(result.meta.hasMore);
  setLastDocId(result.meta.lastDocId);
};

return (
  <div>
    {relationships.map(rel => <RelationshipCard key={rel.id} {...rel} />)}
    {hasMore && <button onClick={loadMore}>もっと見る</button>}
  </div>
);
```

---

## エラーハンドリング

### エラー表示パターン
```typescript
// パターン1: インラインエラー
{error && <p className="error">{error}</p>}

// パターン2: トースト通知
import { toast } from 'react-hot-toast';
toast.error(error.message);

// パターン3: エラーバウンダリ
<ErrorBoundary fallback={<ErrorPage />}>
  <YourComponent />
</ErrorBoundary>
```

### よくあるエラーと対処
```typescript
try {
  await fetchApi('/api/...');
} catch (err) {
  if (err.message.includes('UNAUTHORIZED')) {
    // ログイン画面へリダイレクト
    router.push('/login');
  } else if (err.message.includes('OWNER_ONLY')) {
    // 権限エラー
    alert('この操作はOwnerのみ実行できます');
  } else {
    // その他のエラー
    setError(err.message);
  }
}
```

---

## チェックリスト

### 必須

- [ ] Firestoreへの直接アクセスをしていない
- [ ] すべてのAPI呼び出しに `Authorization` ヘッダーを含めている
- [ ] ローディング状態を表示している
- [ ] エラー状態を表示している
- [ ] 権限による表示制御を実装している（`usePermissions`）

### 推奨

- [ ] 楽観的UI更新を実装している（削除等）
- [ ] フォーム送信中はボタンを無効化している
- [ ] バリデーションエラーをわかりやすく表示している
- [ ] 削除時に確認ダイアログを表示している

---

## まとめ

### フロントエンドの3原則
```
1. Firestoreに直接アクセスしない → 必ずAPI経由
2. 権限チェックは表示制御のみ → 実処理はバックエンド
3. バリデーションはUX用 → セキュリティチェックはバックエンド
```

### 基本的な実装フロー
```
1. useState でデータ・ローディング・エラー状態を管理
2. useEffect でデータ取得
3. fetchApi でAPI呼び出し
4. try-catch でエラーハンドリング
5. usePermissions で表示制御
```

### 次のステップ

- [06-firestore-security.md](06-firestore-security.md) - Firestoreセキュリティルール
- [07-validation.md](07-validation.md) - バリデーション詳細
- `docs/examples/frontend/` - 完全なコード例

