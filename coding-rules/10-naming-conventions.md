# 命名規則

**最終更新**: 2025年10月26日

このドキュメントでは、ファイル名、関数名、変数名などの命名規則を説明します。

---

## 📋 基本方針
```
- 英語を使用
- 意味が明確であること
- 省略形は避ける（一般的なものを除く）
- 一貫性を保つ
```

---

## ファイル命名

### コンポーネント
```
PascalCase.tsx

✅ 良い例
RelationshipModal.tsx
BusinessCardList.tsx
DashboardLayout.tsx

❌ 悪い例
relationship-modal.tsx
relationshipModal.tsx
Relationship_Modal.tsx
```

### ユーティリティ・ライブラリ
```
kebab-case.ts または camelCase.ts

✅ 良い例
api-client.ts
format-date.ts
firebase-admin.ts

❌ 悪い例
ApiClient.ts
FormatDate.ts
```

### API Routes
```
kebab-case.ts

✅ 良い例
route.ts
[id]/route.ts
ai-suggestions/route.ts

❌ 悪い例
Route.ts
aiSuggestions.ts
```

---

## 関数命名

### API関数
```typescript
// CRUD操作
getRelationships()
createRelationship()
updateRelationship()
deleteRelationship()

// 特定の操作
generateAISuggestions()
exportToCSV()
sendInvitationEmail()
```

### イベントハンドラ
```typescript
// handle + 動詞 + 名詞
handleSubmit()
handleDelete()
handleInputChange()
handleModalClose()

// on + 名詞 + 動詞（props）
onModalClose()
onCardSelect()
onSuccess()
```

### ユーティリティ関数
```typescript
// 判定
isOwner()
isMember()
isAuthenticated()
hasPermission()

// 変換・整形
formatDate()
formatCurrency()
parseJSON()
validateEmail()

// 取得
getWorkspaceId()
getUserRole()
```

---

## 変数命名

### 状態管理
```typescript
// useState
const [isLoading, setIsLoading] = useState(false);
const [hasError, setHasError] = useState(false);
const [selectedCard, setSelectedCard] = useState(null);
const [relationships, setRelationships] = useState([]);

// boolean
const [isOpen, setIsOpen] = useState(false);
const [isSubmitting, setIsSubmitting] = useState(false);
const [canDelete, setCanDelete] = useState(false);
```

### データ・ID
```typescript
// ID
const workspaceId = '...';
const businessCardId = '...';
const relationshipId = '...';

// Firestore参照
const cardRef = doc(db, 'cards', cardId);
const workspaceRef = doc(db, 'workspaces', workspaceId);

// データ
const relationships = [...];
const businessCard = {...};
const userData = {...};
```

### フラグ・条件
```typescript
// can + 動詞
const canDelete = user?.role === 'owner';
const canEdit = isMember(uid, workspaceId);

// is + 形容詞
const isOwner = user?.role === 'owner';
const isLoading = true;
const isValid = validateInput(data);

// has + 名詞
const hasError = error !== null;
const hasMore = meta.hasMore;
```

---

## 定数命名

### 大文字スネークケース
```typescript
// エラーコード
export const ERROR_CODES = {
  UNAUTHORIZED: 'UNAUTHORIZED',
  WORKSPACE_NOT_FOUND: 'WORKSPACE_NOT_FOUND',
  OWNER_ONLY: 'OWNER_ONLY',
} as const;

// API パス
export const API_PATHS = {
  RELATIONSHIPS: '/api/relationships',
  BUSINESS_CARDS: '/api/cards',
  DEALS: '/api/deals',
} as const;

// 設定値
export const CONFIG = {
  MAX_UPLOAD_SIZE: 5 * 1024 * 1024, // 5MB
  PAGE_SIZE: 20,
  TOKEN_EXPIRY: 3600,
} as const;
```

---

## 型命名

### インターフェース・型
```typescript
// PascalCase
interface User {
  uid: string;
  email: string;
  role: UserRole;
}

interface WorkspaceMember {
  uid: string;
  role: UserRole;
  joinedAt: Timestamp;
}

type UserRole = 'owner' | 'member';

// Props型
interface RelationshipCardProps {
  relationship: Relationship;
  onDelete: () => void;
}

// API型
interface ApiSuccessResponse<T = any> {
  data: T;
  success: boolean;
}

interface ApiErrorResponse {
  error: string;
  message: string;
  statusCode: number;
}
```

---

## コレクション・フィールド命名

### Firestore コレクション
```
小文字 + 複数形

✅ 良い例
workspaces
businessCards
relationships
deals
members

❌ 悪い例
Workspaces
business_cards
relationship
Deal
```

### Firestore フィールド
```
camelCase

✅ 良い例
createdAt
updatedAt
businessCardId
workspaceId
displayName

❌ 悪い例
created_at
CreatedAt
business_card_id
```

---

## カスタムフック命名
```typescript
// use + 名詞
useAuth()
useWorkspace()
usePermissions()

// use + 形容詞 + 名詞
useCurrentUser()
useAuthUser()
```

---

## CSS クラス命名

### Tailwind CSS
```typescript
// そのまま使用
className="bg-blue-500 text-white p-4 rounded"

// 条件付き
className={`card ${isActive ? 'active' : ''}`}
```

### カスタムCSS（BEM）
```css
/* Block__Element--Modifier */
.card { }
.card__title { }
.card__button { }
.card--featured { }
```

---

## ディレクトリ命名
```
kebab-case

✅ 良い例
components/
  features/
    business-cards/
    relationships/
  ui/
    button/
    modal/

❌ 悪い例
Components/
BusinessCards/
business_cards/
```

---

## よくある省略形

### 許可される省略
```typescript
// 一般的な略語
const id = '...';           // identifier
const uid = '...';          // user id
const url = '...';          // uniform resource locator
const api = '...';          // application programming interface
const db = firestore();     // database
const auth = getAuth();     // authentication
const ref = doc(...);       // reference
const doc = {...};          // document
const msg = '...';          // message（ログ等で）
const err = new Error();    // error（catch句で）
```

### 避けるべき省略
```typescript
// ❌ 不明瞭な省略
const rel = {...};          // relationship
const biz = {...};          // business
const ws = '...';           // workspace
const usr = {...};          // user

// ✅ 完全な単語を使用
const relationship = {...};
const business = {...};
const workspace = '...';
const user = {...};
```

---

## チェックリスト

### ファイル

- [ ] コンポーネントは PascalCase
- [ ] ユーティリティは kebab-case
- [ ] 意味が明確

### 関数

- [ ] 動詞で始まる
- [ ] 動作が明確
- [ ] 一貫性がある

### 変数

- [ ] boolean は is/has/can で始まる
- [ ] 配列は複数形
- [ ] 意味が明確

### 定数

- [ ] 大文字スネークケース
- [ ] as const を使用

---

## 次のステップ

- [04-api-implementation.md](04-api-implementation.md) - API実装
- [05-frontend-implementation.md](05-frontend-implementation.md) - フロントエンド実装

