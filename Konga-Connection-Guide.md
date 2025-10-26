# Konga 連接 Kong Admin API 指南

## 問題解決歷程

### 原始問題
- Konga 無法連接到 Kong Admin API
- 錯誤信息：`kong_version validation error`
- 原因：Kong Admin API 只綁定到 localhost (127.0.0.1:8444)

### 解決方案

1. **修改 Kong Helm Values** ([`kong-values.yaml`](kong-values.yaml:1))
   - 啟用 Admin API 服務
   - 配置監聽所有網絡接口 (0.0.0.0:8001)
   - 創建 ClusterIP 服務供集群內部訪問

2. **更新 Konga 配置** ([`konga-deployment.yaml`](konga-deployment.yaml:24))
   - 修改 KONG_ADMIN_URL 為正確的服務地址
   - 使用: `http://kong-kong-admin.kong.svc.cluster.local:8001`

## Konga 連接步驟

### 1. 訪問 Konga UI

通過 Ingress 訪問：
```
http://localhost/konga
```

### 2. 登入 Konga

使用之前創建的帳號：
- Email: `test@example.com`
- Password: `admin123`

### 3. 創建 Kong 連接

在 Konga 首頁點擊 "CREATE CONNECTION"：

- **Name**: Local Kong Cluster
- **Kong Admin URL**: `http://kong-kong-admin.kong.svc.cluster.local:8001`

點擊 "CREATE CONNECTION" 按鈕。

### 4. 驗證連接

成功連接後，您應該能看到：
- Kong 版本：3.9.1
- 所有已配置的 Services、Routes、Plugins 等

## 技術細節

### Kong Admin API 服務

```bash
# 查看 Admin API 服務
kubectl get svc kong-kong-admin -n kong

# 服務詳情
Name:              kong-kong-admin
Type:              ClusterIP
IP:                10.109.24.17
Port:              kong-admin 8001/TCP
Port:              kong-admin-tls 8444/TCP
```

### 從 Konga Pod 測試連接

```bash
# 獲取 Konga pod 名稱
KONGA_POD=$(kubectl get pod -n kong -l app=konga -o jsonpath='{.items[0].metadata.name}')

# 測試連接（使用 wget，因為 Konga 容器沒有 curl）
kubectl exec -n kong $KONGA_POD -- wget -qO- http://kong-kong-admin.kong.svc.cluster.local:8001/
```

**測試結果**：
```json
{
  "tagline": "Welcome to kong",
  "version": "3.9.1",
  "lua_version": "LuaJIT 2.1.0-20231117.1",
  "node_id": "3ebaaa1f-9ef8-44b0-a77a-1f88dda06d64",
  "edition": "community",
  "hostname": "kong-kong-7bcb8bf496-6ltr5"
}
```

### Konga 服務信息

```bash
# Konga 服務
kubectl get svc -n kong konga

Name:              konga
Type:              ClusterIP
IP:                10.110.8.134
Port:              1337/TCP

# Konga Ingress
kubectl get ingress -n kong konga-ingress

Name:              konga-ingress
Class:             <none>
Hosts:             *
Address:           10.104.171.153
Ports:             80
```

## 常見問題

### Q: 為什麼不能使用 Kong Manager (port 8002)？
A: Port 8002 是 Kong Manager UI (HTML 界面)，不是 Admin API。Konga 需要連接到 Admin API (port 8001) 來進行管理操作。

### Q: Admin API 是否安全？
A: 當前配置使用 ClusterIP 服務類型，只能在 Kubernetes 集群內部訪問，不會暴露到外部網絡。

### Q: 可以從集群外部訪問 Admin API 嗎？
A: 不建議。Admin API 具有完全的管理權限，應該只在集群內部訪問。如需外部訪問，請配置適當的認證和授權機制。

### Q: Konga 連接失敗怎麼辦？
A: 檢查以下幾點：
1. Kong Admin API 服務是否正常運行
2. Konga Pod 是否能訪問 Kong Admin API
3. KONG_ADMIN_URL 環境變量是否正確配置
4. 網絡策略是否允許 Konga 訪問 Kong

## 快速參考

### 訪問信息
- **Konga UI**: `http://localhost/konga`
- **登入帳號**: `test@example.com`
- **登入密碼**: `admin123`
- **Kong Admin API**: `http://kong-kong-admin.kong.svc.cluster.local:8001`

### 常用管理任務

#### 1. 查看所有 Services
在 Konga 中：Services → 查看所有已配置的服務

#### 2. 創建新的 Route
在 Konga 中：Routes → CREATE ROUTE → 填寫路由信息

#### 3. 配置 Plugin
在 Konga 中：選擇 Service 或 Route → Plugins → ADD PLUGIN

#### 4. 管理 Consumers
在 Konga 中：Consumers → CREATE CONSUMER → 配置認證憑證

#### 5. 查看 Kong 狀態
在 Konga 中：Dashboard → 查看 Kong 節點狀態和統計信息

### 驗證命令

```bash
# 檢查 Konga Pod 狀態
kubectl get pods -n kong -l app=konga

# 查看 Konga 日誌
kubectl logs -n kong -l app=konga --tail=20

# 檢查 Kong Admin API 服務
kubectl get svc -n kong kong-kong-admin

# 從 Konga Pod 測試連接
KONGA_POD=$(kubectl get pod -n kong -l app=konga -o jsonpath='{.items[0].metadata.name}')
kubectl exec -n kong $KONGA_POD -- wget -qO- http://kong-kong-admin.kong.svc.cluster.local:8001/
```

## 相關文件

- Kong Helm Values: [`kong-values.yaml`](kong-values.yaml:1)
- Konga 部署配置: [`konga-deployment.yaml`](konga-deployment.yaml:1)
- Konga Ingress 配置: [`konga-ingress.yaml`](konga-ingress.yaml:1)
- 系統配置摘要: [`System-Configuration-Summary.md`](System-Configuration-Summary.md:1)
- Konga 註冊問題解決: [`Konga-Registration-Issue-Resolution.md`](Konga-Registration-Issue-Resolution.md:1)
- 外部訪問指南: [`External-Access-Guide.md`](External-Access-Guide.md:1)

## 下一步

1. **在 Konga 中管理 Kong**
   - 創建新的 Services 和 Routes
   - 配置各種 Plugins（認證、限流、日誌等）
   - 管理 Consumers 和憑證

2. **監控和維護**
   - 定期檢查 Kong 和 Konga 的運行狀態
   - 查看日誌以排查問題
   - 備份 Konga 和 Kong 的配置

3. **安全加固**
   - 考慮為 Konga 添加認證機制
   - 配置 RBAC 權限控制
   - 定期更新密碼和憑證