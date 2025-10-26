
# API 示範系統教學文檔

## 目錄
1. [系統概述](#系統概述)
2. [部署步驟](#部署步驟)
3. [使用示範網頁](#使用示範網頁)
4. [API 端點詳細說明](#api-端點詳細說明)
5. [故障排除指南](#故障排除指南)
6. [如何添加新的 API 端點](#如何添加新的-api-端點)

---

## 系統概述

### 什麼是 Simple API 示範系統？

Simple API 是一個輕量級的 Node.js API 服務，專門設計用於演示 Kong API Gateway 的功能。它提供了多個 RESTful API 端點，展示了：

- ✅ **API Key 認證** - 使用 Kong 的 key-auth 插件保護 API
- ✅ **路由管理** - 通過 Kong Ingress 配置路由規則
- ✅ **互動式測試** - 提供 HTML 網頁介面進行即時測試
- ✅ **多種 HTTP 方法** - 支持 GET 和 POST 請求
- ✅ **JSON 響應** - 標準的 RESTful API 響應格式

### 架構圖

```
┌─────────────────┐
│   瀏覽器/客戶端   │
│  (demo-webpage) │
└────────┬────────┘
         │ HTTP Request
         │ (with API Key)
         ▼
┌─────────────────┐
│  Kong Gateway   │
│   (Port 8000)   │
│                 │
│  ┌───────────┐  │
│  │ key-auth  │  │ ← 驗證 API Key
│  │  Plugin   │  │
│  └───────────┘  │
└────────┬────────┘
         │ Forwarded Request
         ▼
┌─────────────────┐
│   Simple API    │
│  (Node.js App)  │
│   Port 3000     │
│                 │
│  Endpoints:     │
│  - /simple-api/api/hello   │
│  - /simple-api/api/time    │
│  - /simple-api/api/user/:id│
│  - /simple-api/api/data    │
└─────────────────┘
```

### 組件說明

| 組件 | 描述 | 位置 |
|------|------|------|
| **simple-api** | Node.js API 服務 | default namespace |
| **simple-api-ingress** | Kong Ingress 配置 | default namespace |
| **simple-api-key-auth** | API Key 認證插件 | default namespace |
| **demo-webpage.html** | 互動式測試網頁 | 項目根目錄 |

---

## 部署步驟

### 前置條件

在部署 Simple API 之前，請確保：

1. ✅ Kong Gateway 已成功部署並運行
2. ✅ Kong Ingress Controller 正常工作
3. ✅ 已創建至少一個 Kong Consumer 和 API Key

如果尚未完成上述步驟，請參考 [`Kong-Deployment-SOP.md`](Kong-Deployment-SOP.md)。

### 步驟 1: 部署 Simple API 服務

部署包含 API 代碼、Deployment 和 Service 的完整配置：

```bash
# 部署 Simple API
kubectl apply -f simple-api-deployment.yaml

# 驗證部署狀態
kubectl get pods -n default -l app=simple-api
kubectl get svc -n default simple-api
```

**預期輸出**:
```
NAME                          READY   STATUS    RESTARTS   AGE
simple-api-7d8b9c6e5a-abcde   1/1     Running   0          30s
simple-api-7d8b9c6e5a-fghij   1/1     Running   0          30s

NAME         TYPE        CLUSTER-IP      EXTERNAL-IP   PORT(S)   AGE
simple-api   ClusterIP   10.96.123.45   <none>        80/TCP    30s
```

**配置說明**:
- **副本數**: 2 個 Pod 用於高可用性
- **資源限制**: CPU 200m, Memory 128Mi
- **健康檢查**: 使用 `/health` 端點進行 liveness 和 readiness 探測
- **端口**: 內部端口 3000，Service 端口 80

### 步驟 2: 配置 Kong Ingress 和認證

部署 Ingress 規則和 API Key 認證插件：

```bash
# 部署 Ingress 和認證插件
kubectl apply -f simple-api-ingress.yaml

# 驗證 Ingress 創建
kubectl get ingress -n default simple-api-ingress
kubectl describe ingress -n default simple-api-ingress
```

**預期輸出**:
```
NAME                 CLASS   HOSTS   ADDRESS   PORTS   AGE
simple-api-ingress   kong    *                 80      10s
```

**配置詳情**:
- **路徑**: `/simple-api` (Prefix 匹配)
- **實際 API 端點**: `/simple-api/api/*` (例如：`/simple-api/api/hello`)
- **插件**: `simple-api-key-auth` (key-auth)
- **認證方式**: Header (`apikey`) 或 Query Parameter (`apikey`)
- **Strip Path**: false (保留完整路徑)

> **路徑變更說明**: 為了避免與其他服務的路徑衝突，Simple API 現在使用 `/simple-api` 作為基礎路徑前綴。所有 API 端點都需要通過 `/simple-api/api/*` 訪問。

### 步驟 3: 創建 API Consumer 和 Key（如果尚未創建）

如果您還沒有 Consumer 和 API Key，請創建：

```bash
# 創建 API Key Secret
kubectl apply -f consumer-secret.yaml

# 創建 Kong Consumer
kubectl apply -f consumer.yaml

# 驗證 Consumer 創建
kubectl get kongconsumer -n default
```

**預期輸出**:
```
NAME        AGE
test-user   5s
```

### 步驟 4: 測試 API 訪問

#### 4.1 獲取 Kong Gateway 訪問信息

```bash
# 獲取 Kong Gateway IP 和端口
export KONG_IP=$(minikube ip)
export KONG_PORT=$(kubectl get svc -n kong kong-kong-proxy -o jsonpath='{.spec.ports[?(@.port==80)].nodePort}')

echo "Kong Gateway URL: http://$KONG_IP:$KONG_PORT"
```

#### 4.2 測試無認證訪問（應該失敗）

```bash
# 測試無 API Key 的請求（應返回 401）
curl -i http://$KONG_IP:$KONG_PORT/simple-api/api/hello
```

**預期響應**:
```
HTTP/1.1 401 Unauthorized
...
{"message":"No API key found in request"}
```

#### 4.3 測試有認證訪問（應該成功）

```bash
# 使用 API Key 測試（應返回 200）
curl -i -H "apikey: my-super-secret-key" http://$KONG_IP:$KONG_PORT/simple-api/api/hello
```

**預期響應**:
```
HTTP/1.1 200 OK
...
{
  "message": "Hello from Simple API!",
  "timestamp": "2025-10-25T08:00:00.000Z",
  "version": "1.0.0"
}
```

### 步驟 5: 部署示範網頁（可選）

示範網頁提供了一個友好的圖形界面來測試 API：

#### 5.1 在本地打開網頁

```bash
# 直接在瀏覽器中打開
# Linux/Mac:
xdg-open demo-webpage.html  # Linux
open demo-webpage.html      # Mac

# Windows:
start demo-webpage.html
```

#### 5.2 配置網頁

1. 在網頁中輸入 Kong Gateway URL：`http://<KONG_IP>:<KONG_PORT>`
2. 輸入您的 API Key：`my-super-secret-key`（或您創建的其他 key）
3. 點擊各個 API 端點的「測試」按鈕

---

## 使用示範網頁

### 網頁功能概述

示範網頁 ([`demo-webpage.html`](demo-webpage.html)) 提供了一個完整的互動式測試環境：

#### 主要功能

1. **配置管理**
   - 設置 Kong Gateway URL
   - 配置 API Key
   - 即時更新配置

2. **API 端點測試**
   - 一鍵測試所有端點
   - 自定義請求參數
   - 實時查看請求和響應

3. **響應展示**
   - 語法高亮的 JSON 顯示
   - HTTP 狀態碼指示器
   - 請求耗時統計

### 使用步驟

#### 1. 配置 Kong Gateway 連接

在「配置設定」區域：

```
Kong Gateway URL: http://$(minikube ip):30170
API Key: my-super-secret-key
```

> **提示**: 使用上面步驟 4.1 中獲取的 Kong Gateway URL

#### 2. 測試各個 API 端點

##### GET /simple-api/api/hello
- **功能**: 返回歡迎訊息和系統資訊
- **操作**: 點擊「測試」按鈕
- **預期響應**:
```json
{
  "message": "Hello from Simple API!",
  "timestamp": "2025-10-25T08:00:00.000Z",
  "version": "1.0.0"
}
```

##### GET /simple-api/api/time
- **功能**: 返回當前伺服器時間
- **操作**: 點擊「測試」按鈕
- **預期響應**:
```json
{
  "timestamp": "2025-10-25T08:00:00.000Z",
  "unix": 1729843200,
  "timezone": "UTC",
  "formatted": "Fri, 25 Oct 2025 08:00:00 GMT"
}
```

##### GET /simple-api/api/user/:id
- **功能**: 獲取用戶資訊
- **操作**: 
  1. 在輸入框中輸入用戶 ID（1, 2, 或 3）
  2. 點擊「測試」按鈕
- **預期響應** (ID=1):
```json
{
  "success": true,
  "data": {
    "id": "1",
    "name": "Alice",
    "email": "alice@example.com",
    "role": "admin"
  }
}
```

##### POST /simple-api/api/data
- **功能**: 發送 JSON 數據到伺服器
- **操作**:
  1. 在文本框中編輯 JSON 數據
  2. 點擊「測試」按鈕
- **示例請求**:
```json
{
  "name": "測試",
  "value": 123
}
```
- **預期響應**:
```json
{
  "success": true,
  "message": "Data received successfully",
  "receivedData": {
    "name": "測試",
    "value": 123
  },
  "timestamp": "2025-10-25T08:00:00.000Z"
}
```

#### 3. 理解響應信息

響應區域顯示完整的請求和響應信息：

```json
{
  "request": {
    "requestId": 1,
    "timestamp": "2025-10-25T08:00:00.000Z",
    "method": "GET",
    "url": "http://192.168.49.2:30170/simple-api/api/hello",
    "headers": {
      "Content-Type": "application/json",
      "apikey": "my-secret-key"
    }
  },
  "response": {
    "status": 200,
    "statusText": "OK",
    "headers": {...},
    "body": {...},
    "duration": "45ms"
  }
}
```

### 常見使用場景

#### 場景 1: 測試 API Key 認證

1. **不使用 API Key**:
   - 清空 API Key 輸入框
   - 測試任何端點
   - 應該收到 `401 Unauthorized` 錯誤

2. **使用錯誤的 API Key**:
   - 輸入錯誤的 API Key
   - 測試任何端點
   - 應該收到 `401 Unauthorized` 錯誤

3. **使用正確的 API Key**:
   - 輸入正確的 API Key
   - 測試任何端點
   - 應該收到 `200 OK` 響應

#### 場景 2: 測試不同的用戶

```bash
# 可用的用戶 ID: 1, 2, 3
# 用戶 1: Alice (admin)
# 用戶 2: Bob (user)
# 用戶 3: Charlie (user)
```

在網頁中測試：
1. 輸入 ID `1` → 獲取 Alice 的資訊
2. 輸入 ID `2` → 獲取 Bob 的資訊
3. 輸入 ID `99` → 收到 404 錯誤

#### 場景 3: 測試 POST 請求

嘗試不同的 JSON 數據：

```json
// 簡單對象
{"name": "測試", "value": 123}

// 複雜對象
{
  "user": {
    "name": "John",
    "age": 30
  },
  "items": [1, 2, 3]
}

// 無效 JSON（測試錯誤處理）
{invalid json}
```

---

## API 端點詳細說明

### 端點總覽

| 端點 | 方法 | 描述 | 認證 |
|------|------|------|------|
| `/simple-api/api/hello` | GET | 返回歡迎訊息 | 需要 |
| `/simple-api/api/time` | GET | 返回伺服器時間 | 需要 |
| `/simple-api/api/user/:id` | GET | 獲取用戶資訊 | 需要 |
| `/simple-api/api/data` | POST | 接收 JSON 數據 | 需要 |
| `/health` | GET | 健康檢查 | 不需要 |

> **注意**: 所有 API 端點現在都需要 `/simple-api` 前綴。這是為了避免與 Kong 管理 API 或其他服務的路徑衝突。

### 1. GET /simple-api/api/hello

**描述**: 返回歡迎訊息和 API 版本資訊

**請求示例**:
```bash
curl -H "apikey: my-super-secret-key" \
  http://$KONG_IP:$KONG_PORT/simple-api/api/hello
```

**響應示例**:
```json
{
  "message": "Hello from Simple API!",
  "timestamp": "2025-10-25T08:00:00.000Z",
  "version": "1.0.0"
}
```

**狀態碼**:
- `200 OK`: 成功
- `401 Unauthorized`: 缺少或無效的 API Key

### 2. GET /simple-api/api/time

**描述**: 返回當前伺服器時間的多種格式

**請求示例**:
```bash
curl -H "apikey: my-super-secret-key" \
  http://$KONG_IP:$KONG_PORT/simple-api/api/time
```

**響應示例**:
```json
{
  "timestamp": "2025-10-25T08:00:00.000Z",
  "unix": 1729843200,
  "timezone": "UTC",
  "formatted": "Fri, 25 Oct 2025 08:00:00 GMT"
}
```

**響應欄位**:
- `timestamp`: ISO 8601 格式時間
- `unix`: Unix 時間戳（秒）
- `timezone`: 時區
- `formatted`: 格式化的時間字符串

**狀態碼**:
- `200 OK`: 成功
- `401 Unauthorized`: 缺少或無效的 API Key

### 3. GET /simple-api/api/user/:id

**描述**: 根據用戶 ID 獲取用戶資訊

**路徑參數**:
- `id`: 用戶 ID（可用值: 1, 2, 3）

**請求示例**:
```bash
# 獲取用戶 1 的資訊
curl -H "apikey: my-super-secret-key" \
  http://$KONG_IP:$KONG_PORT/simple-api/api/user/1
```

**成功響應** (200 OK):
```json
{
  "success": true,
  "data": {
    "id": "1",
    "name": "Alice",
    "email": "alice@example.com",
    "role": "admin"
  }
}
```

**失敗響應** (404 Not Found):
```json
{
  "success": false,
  "error": "User not found",
  "availableIds": ["1", "2", "3"]
}
```

**可用用戶**:
- ID `1`: Alice (admin)
- ID `2`: Bob (user)
- ID `3`: Charlie (user)

**狀態碼**:
- `200 OK`: 用戶找到
- `404 Not Found`: 用戶不存在
- `401 Unauthorized`: 缺少或無效的 API Key

### 4. POST /simple-api/api/data

**描述**: 接收並回顯 JSON 數據

**請求頭**:
- `Content-Type: application/json`
- `apikey: <your-api-key>`

**請求體**: 任何有效的 JSON 對象

**請求示例**:
```bash
curl -X POST \
  -H "apikey: my-secret-key" \
  -H "Content-Type: application/json" \
  -d '{"name":"測試","value":123}' \
  http://$KONG_IP:$KONG_PORT/simple-api/api/data
```

**成功響應** (200 OK):
```json
{
  "success": true,
  "message": "Data received successfully",
  "receivedData": {
    "name": "測試",
    "value": 123
  },
  "timestamp": "2025-10-25T08:00:00.000Z"
}
```

**失敗響應** (400 Bad Request):
```json
{
  "success": false,
  "error": "Invalid JSON",
  "message": "Unexpected token..."
}
```

**狀態碼**:
- `200 OK`: 數據接收成功
- `400 Bad Request`: 無效的 JSON
- `401 Unauthorized`: 缺少或無效的 API Key

### 5. GET /health

**描述**: 健康檢查端點（不需要認證）

**請求示例**:
```bash
curl http://$KONG_IP:$KONG_PORT/health
```

**響應示例**:
```json
{
  "status": "healthy"
}
```

**狀態碼**:
- `200 OK`: 服務健康

> **注意**: 此端點不需要 API Key，用於 Kubernetes 健康檢查

---

## 故障排除指南

### 問題 1: 無法訪問 API（連接被拒絕）

**症狀**:
```
curl: (7) Failed to connect to 192.168.49.2 port 30170: Connection refused
```

**可能原因**:
1. Kong Gateway 未運行
2. Minikube 未啟動
3. 端口號錯誤

**解決方案**:

```bash
# 1. 檢查 Minikube 狀態
minikube status

# 2. 檢查 Kong Gateway
kubectl get pods -n kong
kubectl get svc -n kong kong-gateway-proxy

# 3. 重新獲取正確的訪問信息
export KONG_IP=$(minikube ip)
export KONG_PORT=$(kubectl get svc -n kong kong-gateway-proxy -o jsonpath='{.spec.ports[?(@.port==80)].nodePort}')
echo "Kong URL: http://$KONG_IP:$KONG_PORT"
```

### 問題 2: 收到 401 Unauthorized 錯誤

**症狀**:
```json
{
  "message": "No API key found in request"
}
```

**可能原因**:
1. 未提供 API Key
2. API Key 錯誤
3. Header 名稱錯誤

**解決方案**:

```bash
# 1. 檢查 Consumer 和 Secret
kubectl get kongconsumer -n default
kubectl get secret -n default -l konghq.com/credential=key-auth

# 2. 查看 Secret 中的 API Key
kubectl get secret test-user-key -n default -o jsonpath='{.data.key}' | base64 -d
echo

# 3. 使用正確的 Header 名稱測試
curl -H "apikey: <your-actual-key>" \
  http://$KONG_IP:$KONG_PORT/simple-api/api/hello
```

### 問題 3: 收到 404 Not Found 錯誤

**症狀**:
```json
{
  "message": "no Route matched with those values"
}
```

**可能原因**:
1. Ingress 未正確配置
2. 路徑錯誤
3. Ingress Controller 未運行

**解決方案**:

```bash
# 1. 檢查 Ingress 狀態
kubectl get ingress -n default simple-api-ingress
kubectl describe ingress -n default simple-api-ingress

# 2. 檢查 Ingress Controller
kubectl get pods -n kong -l app.kubernetes.io/name=ingress-kong

# 3. 查看 Kong 配置
kubectl logs -n kong -l app.kubernetes.io/name=ingress-kong --tail=50

# 4. 確認路徑正確
# 正確: /simple-api/api/hello
# 錯誤: /api/hello (缺少 /simple-api 前綴)
# 錯誤: /hello (缺少完整路徑)
```

### 問題 4: Simple API Pod 無法啟動

**症狀**:
```
simple-api-xxx   0/1     CrashLoopBackOff   3          2m
```

**解決方案**:

```bash
# 1. 查看 Pod 狀態
kubectl get pods -n default -l app=simple-api

# 2. 查看 Pod 日誌
kubectl logs -n default -l app=simple-api --tail=50

# 3. 查看 Pod 詳細信息
kubectl describe pod -n default -l app=simple-api

# 4. 常見問題:
# - ConfigMap 未創建: kubectl get cm simple-api-code
# - 資源不足: kubectl top nodes
# - 鏡像拉取失敗: 檢查網絡連接
```

### 問題 5: 示範網頁無法連接

**症狀**:
- 網頁顯示連接錯誤
- CORS 錯誤

**解決方案**:

```bash
# 1. 確認 Kong Gateway 可訪問
curl -I http://$KONG_IP:$KONG_PORT/simple-api/api/hello

# 2. 檢查瀏覽器控制台
# - 打開開發者工具 (F12)
# - 查看 Console 和 Network 標籤
# - 確認請求 URL 正確

# 3. 確認 CORS 設置
# Simple API 已配置 CORS，應該不會有問題
# 如果仍有問題，可以添加 CORS 插件到 Kong
```

### 問題 6: API 響應緩慢

**症狀**:
- 請求耗時超過 1 秒
- 網頁顯示超時

**解決方案**:

```bash
# 1. 檢查 Pod 資源使用
kubectl top pods -n default -l app=simple-api

# 2. 檢查 Pod 數量
kubectl get pods -n default -l app=simple-api

# 3. 如需要，增加副本數
kubectl scale deployment simple-api -n default --replicas=3

# 4. 檢查網絡延遲
time curl -H "apikey: my-secret-key" \
  http://$KONG_IP:$KONG_PORT/simple-api/api/hello
```

### 調試技巧

#### 1. 查看完整的請求流程

```bash
# 啟用 Kong 調試日誌
kubectl set env deployment/kong-gateway -n kong KONG_LOG_LEVEL=debug

# 查看日誌
kubectl logs -n kong -l app.kubernetes.io/name=kong -f
```

#### 2. 直接測試 Simple API（繞過 Kong）

```bash
# Port-forward 到 Simple API
kubectl port-forward -n default svc/simple-api 3000:80

# 在另一個終端測試
curl http://localhost:3000/simple-api/api/hello
```

#### 3. 檢查 Kong 路由配置

```bash
# 進入 Kong Pod
kubectl exec -it -n kong $(kubectl get pod -n kong -l app.kubernetes.io/name=kong -o jsonpath='{.items[0].metadata.name}') -- bash

# 查看路由
curl -s http://localhost:8001/routes | jq

# 查看服務
curl -s http://localhost:8001/services | jq
```

---

## 如何添加新的 API 端點

### 方法 1: 修改現有的 Simple API

#### 步驟 1: 編輯 ConfigMap

編輯 [`simple-api-deployment.yaml`](simple-api-deployment.yaml) 中的 `server.js`：

```javascript
// 添加新端點: GET /simple-api/api/status
if (pathname === '/simple-api/api/status' && method === 'GET') {
  res.writeHead(200, { 'Content-Type': 'application/json' });
  res.end(JSON.stringify({
    status: 'running',
    uptime: process.uptime(),
    memory: process.memoryUsage(),
    timestamp: new Date().toISOString()
  }));
  return;
}
```

#### 步驟 2: 更新部署

```bash
# 應用更新
kubectl apply -f simple-api-deployment.yaml

# 重啟 Pod 以加載新配置
kubectl rollout restart deployment simple-api -n default

# 等待 rollout 完成
kubectl rollout status deployment simple-api -n default
```

#### 步驟 3: 測試新端點

```bash
curl -H "apikey: my-secret-key" \
  http://$KONG_IP:$KONG_PORT/simple-api/api/status
```

### 方法 2: 創建新的後端服務

#### 步驟 1: 創建新服務

創建 `my-new-api-deployment.yaml`:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: my-new-api
  namespace: default
spec:
  replicas: 2
  selector:
    matchLabels:
      app: my-new-api
  template:
    metadata:
      labels:
        app: my-new-api
    spec:
      containers:
      - name: api
        image: your-api-image:latest
        ports:
        - containerPort: 8080
---
apiVersion: v1
kind: Service
metadata:
  name: my-new-api
  namespace: default
spec:
  selector:
    app: my-new-api
  ports:
  - port: 80
    targetPort: 8080
```

#### 步驟 2: 創建 Ingress

創建 `my-new-api-ingress.yaml`:

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: my-new-api-ingress
  namespace: default
  annotations:
    konghq.com/plugins: simple-api-key-auth  # 重用現有認證插件
    konghq.com/strip-path: "false"
spec:
  ingressClassName: kong
  rules:
  - http:
      paths:
      - path: /my-api
        pathType: Prefix
        backend:
          service:
            name: my-new-api
            port:
              number: 80
```

#### 步驟 3: 部署和測試

```bash
# 部署新服務
kubectl apply -f my-new-api-deployment.yaml
kubectl apply -f my-new-api-ingress.yaml

# 測試訪問
curl -H "apikey: my-secret-key" \
  http://$KONG_IP:$KONG_PORT/my-api/endpoint
```

### 方法 3: 添加不同的認證方式

#### 創建 JWT 認證插件

```yaml
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: jwt-auth-plugin
  namespace: default
plugin: jwt
config:
  key_claim_name: iss
  secret_is_base64: false
```

#### 應用到 Ingress

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: jwt-protected-api
  namespace: default
  annotations:
    konghq.com/plugins: jwt-auth-plugin  # 使用 JWT 認證
spec:
  ingressClassName: kong
  rules:
  - http:
      paths:
      - path: /secure-api
        pathType: Prefix
        backend:
          service:
            name: my-secure-api
            port:
              number: 80
```

### 最佳實踐

1. **版本控制**: 為 API 添加版本號（如 `/api/v1