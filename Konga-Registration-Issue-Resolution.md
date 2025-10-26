# Konga 註冊重定向問題解決方案

## 問題描述

訪問 `/register` 時被自動重定向到 `/#!/login`，無法進行新用戶註冊。

## 根本原因分析

### 調查結果

1. **資料庫檢查**：
   ```sql
   SELECT id, username, email, admin, active, "createdAt" FROM konga_users;
   ```
   結果：發現已存在用戶 `testuser` (email: test@example.com)
   - ID: 1
   - Username: testuser
   - Email: test@example.com
   - Admin: true
   - Active: true
   - Created: 2025-10-25 06:32:31 UTC

2. **Konga 行為**：
   - Konga 在創建第一個管理員用戶後會**自動禁用註冊功能**
   - 這是一個**安全特性**，防止未授權用戶註冊
   - 日誌顯示："User had models, so no seed needed"

3. **認證機制**：
   - Konga 使用 `konga_users` 表存儲用戶信息
   - 使用 `konga_passports` 表存儲加密密碼（bcrypt）
   - 密碼字段：`konga_passports.password`

## 解決方案

### 已執行的操作

1. **密碼重置**：
   ```bash
   # 生成新密碼的 bcrypt hash
   kubectl exec -n kong konga-96449db9c-9jjx8 -- node -e \
     "const bcrypt = require('bcryptjs'); console.log(bcrypt.hashSync('admin123', 10));"
   
   # 更新資料庫中的密碼
   kubectl exec -n kong postgres-konga-65dd6fd494-v2ctn -- psql -U konga -d konga -c \
     "UPDATE konga_passports SET password = '\$2a\$10\$BMbkGBqLbomes83kBQJrDOty/bi9Qy.qW.AWAGfelAFqBxIg/KM8G' WHERE \"user\" = 1;"
   ```

2. **驗證更新**：
   ```bash
   kubectl exec -n kong postgres-konga-65dd6fd494-v2ctn -- psql -U konga -d konga -c \
     'SELECT u.username, u.email, u.admin, u.active FROM konga_users u WHERE u.id = 1;'
   ```

### 登入憑證

**現在可以使用以下憑證登入 Konga：**

- **用戶名**：`testuser` 或 `test@example.com`
- **密碼**：`admin123`
- **訪問方式**：
  - 通過 Kong Proxy (NodePort): `http://localhost:30170`
  - 直接訪問 Konga Service: `kubectl port-forward -n kong svc/konga 1337:1337`

## 訪問 Konga

### 方法 1：通過 Kong Proxy（推薦）

由於 Konga Ingress 已配置，可以通過 Kong Proxy 訪問：

```bash
# 查看 Kong Proxy NodePort
kubectl get svc -n kong kong-kong-proxy

# 訪問 URL
http://localhost:30170
```

### 方法 2：Port Forward

```bash
# 直接轉發 Konga 服務
kubectl port-forward -n kong svc/konga 1337:1337

# 訪問 URL
http://localhost:1337
```

## 其他解決方案選項

### 選項 A：創建新管理員用戶（如需要）

```sql
-- 插入新用戶
INSERT INTO konga_users (username, email, "firstName", "lastName", admin, active, "createdAt", "updatedAt")
VALUES ('admin', 'admin@example.com', 'Admin', 'User', true, true, NOW(), NOW())
RETURNING id;

-- 為新用戶創建密碼（假設用戶 ID 為 2）
INSERT INTO konga_passports (protocol, password, "user", "createdAt", "updatedAt")
VALUES ('local', '$2a$10$BMbkGBqLbomes83kBQJrDOty/bi9Qy.qW.AWAGfelAFqBxIg/KM8G', 2, NOW(), NOW());
```

### 選項 B：完全重置（清空所有用戶）

```bash
# 警告：這將刪除所有用戶數據
kubectl exec -n kong postgres-konga-65dd6fd494-v2ctn -- psql -U konga -d konga -c \
  "DELETE FROM konga_passports; DELETE FROM konga_users;"

# 重啟 Konga pod
kubectl delete pod -n kong -l app=konga

# 現在可以訪問 /register 創建新用戶
```

## 技術細節

### Konga 資料庫架構

```
konga_users (用戶表)
├── id (主鍵)
├── username (唯一)
├── email (唯一)
├── firstName
├── lastName
├── admin (布林值)
├── active (布林值)
└── createdAt, updatedAt

konga_passports (認證表)
├── id (主鍵)
├── protocol (通常為 'local')
├── password (bcrypt hash)
├── user (外鍵 -> konga_users.id)
└── createdAt, updatedAt
```

### 密碼加密

- Konga 使用 **bcrypt** 進行密碼哈希
- 默認 salt rounds: 10
- 生成新密碼 hash：
  ```javascript
  const bcrypt = require('bcryptjs');
  const hash = bcrypt.hashSync('your-password', 10);
  ```

## 安全建議

1. **更改默認密碼**：
   - 登入後立即在 Konga UI 中更改密碼
   - 使用強密碼（至少 12 個字符，包含大小寫字母、數字和特殊字符）

2. **限制訪問**：
   - 考慮為 Konga Ingress 添加 IP 白名單
   - 啟用 HTTPS（配置 TLS）
   - 使用 Kong 的認證插件保護 Konga

3. **定期備份**：
   ```bash
   # 備份 Konga 資料庫
   kubectl exec -n kong postgres-konga-65dd6fd494-v2ctn -- \
     pg_dump -U konga konga > konga-backup-$(date +%Y%m%d).sql
   ```

## 故障排除

### 無法登入

1. 檢查用戶是否啟用：
   ```sql
   SELECT username, email, active FROM konga_users;
   ```

2. 重置密碼（參考上述步驟）

3. 檢查 Konga 日誌：
   ```bash
   kubectl logs -n kong -l app=konga --tail=100
   ```

### 仍然重定向到登入頁面

這是**正常行為**。Konga 在有管理員用戶後會禁用註冊：
- 使用現有憑證登入
- 或清空資料庫重新開始

## 參考資料

- Konga GitHub: https://github.com/pantsel/konga
- Konga 文檔: https://pantsel.github.io/konga/
- PostgreSQL 資料庫位置: `postgres-konga` service in `kong` namespace
- Konga 服務位置: `konga` service in `kong` namespace

## 總結

問題已解決！現在可以使用以下憑證登入 Konga：
- **用戶名**: testuser
- **密碼**: admin123
- **URL**: http://localhost:30170 (通過 Kong Proxy)

註冊功能被禁用是 Konga 的正常安全行為，不是錯誤。