# エラーハンドリング

**最終更新**: 2025年10月26日

このドキュメントでは、エラーハンドリングとロギングの実装方法を説明します。

---

## 📋 エラーコード一覧

### 認証・認可エラー

| コード | HTTP | 説明 | 対応 |
|--------|------|------|------|
| `UNAUTHORIZED` | 401 | 認証が必要 | ログイン画面へ |
| `TOKEN_EXPIRED` | 401 | トークン期限切れ | 再ログイン |
| `INVALID_TOKEN` | 401 | 無効なトークン | 再ログイン |
| `WORKSPACE_NOT_FOUND` | 403 | ワークスペース未設定 | 設定画面へ |
| `WORKSPACE_MISMATCH` | 403 | ワークスペース不一致 | エラー表示 |
| `NOT_MEMBER` | 403 | メンバーではない | エラー表示 |
| `OWNER_ONLY` | 403 | Owner専用操作 | エラー表示 |

### 入力エラー

| コード | HTTP | 説明 |
|--------|------|------|
| `INVALID_INPUT` | 400 | バリデーションエラー |
| `NOT_FOUND` | 404 | リソースが存在しない |
| `CONFLICT` | 409 | データの競合 |

### サーバーエラー

| コード | HTTP | 説明 |
|--------|------|------|
| `INTERNAL_SERVER_ERROR` | 500 | サーバーエラー |
| `METHOD_NOT_ALLOWED` | 405 | 許可されていないメソッド |

---

## バックエンドのエラーハンドリング

### エラーハンドリング関数
```typescript
// lib/api/errors.ts

import { NextResponse } from 'next/server';

export const ERROR_MESSAGES = {
  UNAUTHORIZED: 'ログインが必要です',
  TOKEN_EXPIRED: 'セッションが期限切れです。再度ログインしてください',
  INVALID_TOKEN: '無効なトークンです',
  WORKSPACE_NOT_FOUND: 'ワークスペースが見つかりません',
  WORKSPACE_MISMATCH: 'ワークスペースIDが一致しません',
  NOT_MEMBER: 'このワークスペースのメンバーではありません',
  OWNER_ONLY: 'この操作はOwnerのみ実行できます',
  INVALID_INPUT: '入力内容が正しくありません',
  NOT_FOUND: 'データが見つかりません',
  INTERNAL_SERVER_ERROR: 'サーバーエラーが発生しました',
  METHOD_NOT_ALLOWED: '許可されていないメソッドです',
} as const;

export function handleApiError(error: any) {
  // ログ出力
  console.error('[API Error]', {
    message: error.message,
    stack: error.stack,
    timestamp: new Date().toISOString(),
  });

  const errorMessage = error.message;

  // 認証エラー
  if (['UNAUTHORIZED', 'TOKEN_EXPIRED', 'INVALID_TOKEN'].includes(errorMessage)) {
    return NextResponse.json(
      {
        error: errorMessage,
        message: ERROR_MESSAGES[errorMessage],
        statusCode: 401,
      },
      { status: 401 }
    );
  }

  // 認可エラー
  if (['WORKSPACE_NOT_FOUND', 'WORKSPACE_MISMATCH', 'NOT_MEMBER', 'OWNER_ONLY'].includes(errorMessage)) {
    return NextResponse.json(
      {
        error: errorMessage,
        message: ERROR_MESSAGES[errorMessage],
        statusCode: 403,
      },
      { status: 403 }
    );
  }

  // 入力エラー
  if (errorMessage === 'INVALID_INPUT') {
    return NextResponse.json(
      {
        error: 'INVALID_INPUT',
        message: ERROR_MESSAGES.INVALID_INPUT,
        statusCode: 400,
      },
      { status: 400 }
    );
  }

  // Not Found
  if (errorMessage === 'NOT_FOUND') {
    return NextResponse.json(
      {
        error: 'NOT_FOUND',
        message: ERROR_MESSAGES.NOT_FOUND,
        statusCode: 404,
      },
      { status: 404 }
    );
  }

  // デフォルト: 500
  return NextResponse.json(
    {
      error: 'INTERNAL_SERVER_ERROR',
      message: ERROR_MESSAGES.INTERNAL_SERVER_ERROR,
      statusCode: 500,
    },
    { status: 500 }
  );
}
```

### API での使用
```typescript
// app/api/relationships/route.ts

export async function GET(req: NextRequest) {
  try {
    const { uid, workspaceId } = await verifyAuth(req);
    // ... 処理
  } catch (error) {
    return handleApiError(error); // エラーハンドリング
  }
}
```

---

## フロントエンドのエラーハンドリング

### API呼び出し時
```typescript
// lib/api-client.ts

export async function fetchApi<T>(url: string, options: RequestInit = {}): Promise<T> {
  const user = auth.currentUser;
  if (!user) {
    throw new Error('UNAUTHORIZED');
  }
  
  const token = await user.getIdToken();
  
  const response = await fetch(url, {
    ...options,
    headers: {
      'Content-Type': 'application/json',
      'Authorization': `Bearer ${token}`,
      ...options.headers,
    },
  });
  
  if (!response.ok) {
    const errorData = await response.json().catch(() => ({
      error: 'UNKNOWN_ERROR',
      message: 'エラーが発生しました',
    }));
    
    const error = new Error(errorData.message);
    error.name = errorData.error;
    throw error;
  }
  
  return response.json();
}
```

### コンポーネントでのエラー処理
```typescript
// components/RelationshipList.tsx

export function RelationshipList() {
  const [error, setError] = useState<string | null>(null);
  
  useEffect(() => {
    const loadData = async () => {
      try {
        const result = await fetchApi('/api/relationships');
        setRelationships(result.data);
      } catch (err) {
        if (err.name === 'UNAUTHORIZED') {
          // ログイン画面へリダイレクト
          router.push('/login');
        } else if (err.name === 'OWNER_ONLY') {
          setError('この操作はOwnerのみ実行できます');
        } else {
          setError(err.message || 'エラーが発生しました');
        }
      }
    };
    
    loadData();
  }, []);
  
  if (error) {
    return <div className="error">{error}</div>;
  }
  
  // ... 通常の表示
}
```

### トースト通知
```typescript
import { toast } from 'react-hot-toast';

try {
  await fetchApi('/api/relationships', { method: 'POST', ... });
  toast.success('作成しました');
} catch (err) {
  toast.error(err.message || 'エラーが発生しました');
}
```

---

## ロギング

### バックエンドのログ
```typescript
// 成功ログ
console.log('[API Success]', {
  endpoint: '/api/relationships',
  method: 'POST',
  uid,
  workspaceId,
  timestamp: new Date().toISOString(),
});

// エラーログ
console.error('[API Error]', {
  endpoint: '/api/relationships',
  method: 'POST',
  error: error.message,
  stack: error.stack,
  uid,
  workspaceId,
  timestamp: new Date().toISOString(),
});

// 警告ログ
console.warn('[API Warning]', {
  endpoint: '/api/relationships',
  message: 'Rate limit approaching',
  uid,
  timestamp: new Date().toISOString(),
});
```

### フロントエンドのログ
```typescript
// 開発環境のみログ出力
if (process.env.NODE_ENV === 'development') {
  console.log('[UI Action]', {
    component: 'RelationshipForm',
    action: 'submit',
    timestamp: new Date().toISOString(),
  });
}

// エラーは常に出力
console.error('[UI Error]', {
  component: 'RelationshipForm',
  error: error.message,
  timestamp: new Date().toISOString(),
});
```

---

## エラー表示パターン

### インラインエラー
```typescript
{error && (
  <div className="rounded-md bg-red-50 p-4">
    <p className="text-sm text-red-800">{error}</p>
  </div>
)}
```

### トースト通知
```typescript
import { toast } from 'react-hot-toast';

// 成功
toast.success('保存しました');

// エラー
toast.error('エラーが発生しました');

// 警告
toast('確認してください', { icon: '⚠️' });
```

### エラーバウンダリ
```typescript
// components/ErrorBoundary.tsx

import { Component, ReactNode } from 'react';

interface Props {
  children: ReactNode;
  fallback?: ReactNode;
}

interface State {
  hasError: boolean;
  error?: Error;
}

export class ErrorBoundary extends Component<Props, State> {
  constructor(props: Props) {
    super(props);
    this.state = { hasError: false };
  }

  static getDerivedStateFromError(error: Error) {
    return { hasError: true, error };
  }

  componentDidCatch(error: Error, errorInfo: any) {
    console.error('[Error Boundary]', error, errorInfo);
  }

  render() {
    if (this.state.hasError) {
      return this.props.fallback || (
        <div className="p-4">
          <h2>エラーが発生しました</h2>
          <p>{this.state.error?.message}</p>
        </div>
      );
    }

    return this.props.children;
  }
}

// 使用例
<ErrorBoundary fallback={<ErrorPage />}>
  <YourComponent />
</ErrorBoundary>
```

---

## チェックリスト

### バックエンド

- [ ] すべてのAPIで `try-catch` を実装
- [ ] `handleApiError()` を使用
- [ ] 適切なHTTPステータスコードを返す
- [ ] エラーログを出力

### フロントエンド

- [ ] エラー状態を管理（`useState`）
- [ ] エラーメッセージを表示
- [ ] 認証エラー時はログイン画面へ
- [ ] エラーバウンダリを設置（ルートレベル）

---

## 次のステップ

- [04-api-implementation.md](04-api-implementation.md) - API実装
- [05-frontend-implementation.md](05-frontend-implementation.md) - フロントエンド実装

