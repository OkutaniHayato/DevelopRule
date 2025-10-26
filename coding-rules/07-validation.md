# バリデーション

**最終更新**: 2025年10月26日

このドキュメントでは、入力バリデーションの実装方法を説明します。

---

## 📋 基本方針

### フロント・バックの役割分担
```
フロントエンド（UX用）
├─ 即座にフィードバック
├─ 入力中のリアルタイムチェック
└─ 送信前の基本チェック

バックエンド（セキュリティ用・必須）
├─ 最終的な検証
├─ 型チェック
├─ 範囲チェック
└─ ビジネスルールチェック
```

**重要**: フロントのバリデーションはUX改善のため。セキュリティはバックエンドで担保。

---

## バックエンドのバリデーション（Zod）

### スキーマ定義
```typescript
// lib/api/relationships/validation.ts

import { z } from 'zod';

export const relationshipSchema = z.object({
  workspaceId: z.string().min(1, 'ワークスペースIDが必要です'),
  businessCardId: z.string().min(1, '名刺IDが必要です'),
  type: z.enum(['meeting', 'call', 'email', 'other'], {
    errorMap: () => ({ message: '有効なタイプを選択してください' }),
  }),
  memo: z.string().max(1000, 'メモは1000文字以内で入力してください'),
  date: z.string().datetime('有効な日時を入力してください'),
});

export type RelationshipInput = z.infer<typeof relationshipSchema>;
```

### API での使用
```typescript
// app/api/relationships/route.ts

import { relationshipSchema } from '@/lib/api/relationships/validation';

export async function POST(req: NextRequest) {
  const body = await req.json();
  
  // バリデーション
  const validationResult = relationshipSchema.safeParse(body);
  
  if (!validationResult.success) {
    return NextResponse.json(
      {
        error: 'INVALID_INPUT',
        message: '入力内容が正しくありません',
        statusCode: 400,
        details: validationResult.error.errors,
      },
      { status: 400 }
    );
  }
  
  const data = validationResult.data;
  // 処理続行...
}
```

---

## フロントエンドのバリデーション

### React Hook Form を使用
```typescript
// components/RelationshipForm.tsx

import { useForm } from 'react-hook-form';
import { zodResolver } from '@hookform/resolvers/zod';
import { z } from 'zod';

// フロント用のスキーマ（バックエンドより緩い）
const formSchema = z.object({
  type: z.string(),
  memo: z.string().max(1000),
  date: z.string(),
});

type FormData = z.infer<typeof formSchema>;

export function RelationshipForm() {
  const {
    register,
    handleSubmit,
    formState: { errors, isSubmitting },
  } = useForm<FormData>({
    resolver: zodResolver(formSchema),
  });
  
  const onSubmit = async (data: FormData) => {
    await fetchApi('/api/relationships', {
      method: 'POST',
      body: JSON.stringify(data),
    });
  };
  
  return (
    <form onSubmit={handleSubmit(onSubmit)}>
      <textarea {...register('memo')} />
      {errors.memo && <p className="error">{errors.memo.message}</p>}
      
      <button type="submit" disabled={isSubmitting}>
        {isSubmitting ? '保存中...' : '保存'}
      </button>
    </form>
  );
}
```

### 手動バリデーション
```typescript
const [formData, setFormData] = useState({ email: '', memo: '' });
const [errors, setErrors] = useState({});

const validate = () => {
  const newErrors = {};
  
  if (!formData.email.includes('@')) {
    newErrors.email = '有効なメールアドレスを入力してください';
  }
  
  if (formData.memo.length > 1000) {
    newErrors.memo = '1000文字以内で入力してください';
  }
  
  setErrors(newErrors);
  return Object.keys(newErrors).length === 0;
};

const handleSubmit = async () => {
  if (!validate()) return;
  
  await fetchApi('/api/...', { ... });
};
```

---

## よくあるバリデーションパターン

### メールアドレス
```typescript
z.string().email('有効なメールアドレスを入力してください')
```

### 文字数制限
```typescript
z.string()
  .min(1, '必須項目です')
  .max(100, '100文字以内で入力してください')
```

### 数値の範囲
```typescript
z.number()
  .min(0, '0以上の値を入力してください')
  .max(100, '100以下の値を入力してください')
```

### 日付
```typescript
z.string().datetime('有効な日時を入力してください')
```

### 列挙型
```typescript
z.enum(['option1', 'option2', 'option3'], {
  errorMap: () => ({ message: '有効な選択肢を選んでください' }),
})
```

### カスタムバリデーション
```typescript
z.string().refine(
  (val) => val.startsWith('https://'),
  'URLはhttps://で始まる必要があります'
)
```

---

## エラーメッセージ

### 日本語エラーメッセージ
```typescript
export const ERROR_MESSAGES = {
  REQUIRED: '必須項目です',
  INVALID_EMAIL: '有効なメールアドレスを入力してください',
  TOO_LONG: (max: number) => `${max}文字以内で入力してください`,
  TOO_SHORT: (min: number) => `${min}文字以上で入力してください`,
  INVALID_FORMAT: '入力形式が正しくありません',
} as const;
```

### エラー表示
```typescript
// インライン表示
{errors.memo && <p className="text-red-500">{errors.memo.message}</p>}

// トースト通知
import { toast } from 'react-hot-toast';
toast.error(errors.memo.message);
```

---

## チェックリスト

### バックエンド（必須）

- [ ] すべてのPOST/PUT APIでバリデーション実装
- [ ] Zodでスキーマ定義
- [ ] バリデーションエラー時は400を返す
- [ ] エラー詳細を含める（`details`）

### フロントエンド（推奨）

- [ ] 主要なフォームでバリデーション実装
- [ ] エラーメッセージをわかりやすく表示
- [ ] 送信中はボタンを無効化
- [ ] バリデーションエラーを即座に表示

---

## 次のステップ

- [04-api-implementation.md](04-api-implementation.md) - API実装
- [05-frontend-implementation.md](05-frontend-implementation.md) - フロントエンド実装

