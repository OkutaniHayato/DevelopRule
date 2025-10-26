# Firestoreセキュリティルール

**最終更新**: 2025年10月26日

このドキュメントでは、Firestore セキュリティルールの設定と管理方法を説明します。

---

## 📋 基本方針

### 二重防御の原則
```
1. バックエンドAPI: 認証・認可チェック
2. Firestoreルール: 最後の砦

→ 両方で防御することで、万が一の抜け漏れをカバー
```

### ルールの基本構造
```javascript
match /workspaces/{workspaceId}/コレクション/{docId} {
  // 1. 認証チェック: ログインしているか
  // 2. ワークスペースチェック: workspaceIdが一致するか
  // 3. 権限チェック: Owner/Memberか
  allow read, write: if 条件;
}
```

---

## 完全なセキュリティルール
```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {

    // ====== ヘルパー関数 ======
    
    // 認証済みか
    function isAuthenticated() {
      return request.auth != null;
    }

    // Custom Claimsからワークスペース取得
    function getWorkspaceId() {
      return request.auth.token.workspaceId;
    }

    // ワークスペースのメンバーか
    function isMemberOf(workspaceId) {
      return isAuthenticated() && getWorkspaceId() == workspaceId;
    }

    // ワークスペースのOwnerか
    function isOwnerOf(workspaceId) {
      let memberDoc = get(/databases/$(database)/documents/workspaces/$(workspaceId)/members/$(request.auth.uid));
      return memberDoc.data.role == 'owner';
    }

    // ====== ワークスペース ======
    
    match /workspaces/{workspaceId} {
      // 閲覧: メンバー
      allow read: if isMemberOf(workspaceId);
      
      // 更新・削除: Owner
      allow update, delete: if isMemberOf(workspaceId) && isOwnerOf(workspaceId);
    }

    // ====== メンバー管理 ======
    
    match /workspaces/{workspaceId}/members/{memberId} {
      // 閲覧: メンバー
      allow read: if isMemberOf(workspaceId);
      
      // 作成・更新・削除: Owner
      allow create, update, delete: if isMemberOf(workspaceId) && isOwnerOf(workspaceId);
    }

    // ====== 名刺 ======
    
    match /workspaces/{workspaceId}/businessCards/{cardId} {
      // 閲覧: メンバー
      allow read: if isMemberOf(workspaceId);
      
      // 作成・更新: メンバー
      allow create, update: if isMemberOf(workspaceId);
      
      // 削除: Owner
      allow delete: if isMemberOf(workspaceId) && isOwnerOf(workspaceId);
    }

    // ====== 関係履歴 ======
    
    match /workspaces/{workspaceId}/relationships/{relationshipId} {
      allow read: if isMemberOf(workspaceId);
      allow create, update: if isMemberOf(workspaceId);
      allow delete: if isMemberOf(workspaceId) && isOwnerOf(workspaceId);
    }

    // ====== 案件 ======
    
    match /workspaces/{workspaceId}/deals/{dealId} {
      allow read: if isMemberOf(workspaceId);
      allow create, update: if isMemberOf(workspaceId);
      allow delete: if isMemberOf(workspaceId) && isOwnerOf(workspaceId);
    }

    // ====== その他のサブコレクション（汎用） ======
    
    match /workspaces/{workspaceId}/{document=**} {
      allow read: if isMemberOf(workspaceId);
      allow create, update: if isMemberOf(workspaceId);
      allow delete: if isMemberOf(workspaceId) && isOwnerOf(workspaceId);
    }
  }
}
```

---

## ルールの説明

### ヘルパー関数

| 関数 | 説明 | 使用場面 |
|------|------|---------|
| `isAuthenticated()` | ログイン済みか | すべての操作 |
| `getWorkspaceId()` | Custom Claimsから取得 | ワークスペース確認 |
| `isMemberOf()` | メンバーか | 閲覧・編集 |
| `isOwnerOf()` | Ownerか | 削除・管理 |

### 権限マトリクス

| 操作 | 条件 |
|------|------|
| **read** | `isMemberOf(workspaceId)` |
| **create** | `isMemberOf(workspaceId)` |
| **update** | `isMemberOf(workspaceId)` |
| **delete** | `isMemberOf(workspaceId) && isOwnerOf(workspaceId)` |

---

## デプロイ方法

### Firebase CLI でデプロイ
```bash
# 1. ルールファイルを編集
vim firestore.rules

# 2. デプロイ
firebase deploy --only firestore:rules

# 3. 確認
firebase firestore:rules:get
```

### Firebase Console でデプロイ
```
1. Firebase Console を開く
2. Firestore Database → ルール
3. 上記のルールをコピー＆ペースト
4. 「公開」をクリック
```

---

## テスト方法

### Firebase Emulator でテスト
```bash
# Emulator起動
firebase emulators:start

# テストスイート実行
npm run test:firestore
```

### 手動テスト項目
```
✅ Memberがデータを読める
✅ Memberがデータを作成できる
✅ Memberがデータを更新できる
❌ Memberがデータを削除できない
✅ Ownerがデータを削除できる
❌ 他のワークスペースのデータにアクセスできない
❌ ログインしていないユーザーはアクセスできない
```

---

## チェックリスト

- [ ] すべてのコレクションにルールが設定されている
- [ ] `isMemberOf()` で workspaceId をチェックしている
- [ ] DELETE操作は `isOwnerOf()` でチェックしている
- [ ] APIロジックとルールが一致している
- [ ] Emulatorでテストしている
- [ ] 本番環境にデプロイ済み

---

## 次のステップ

- [02-authentication.md](02-authentication.md) - Custom Claims設定
- [03-authorization.md](03-authorization.md) - 権限体系

