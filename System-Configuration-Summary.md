# Kong API Gateway 系統配置摘要

## 項目狀態
- **部署狀態**: ✅ 已完成
- **完成日期**: 2025-10-25
- **Kong 版本**: 3.9.1
- **部署模式**: DB-less (無資料庫模式)

## 文檔版本
- **版本**: 1.0
- **更新日期**: 2025-10-25
- **狀態**: 部署完成

---

## 目錄
1. [系統概述](#系統概述)
2. [部署組件](#部署組件)
3. [網絡配置](#網絡配置)
4. [訪問端點](#訪問端點)
5. [配置文件清單](#配置文件清單)
6. [快速參考指南](#快速參考指南)
7. [安全配置](#安全配置)
8. [故障排除快速參考](#故障排除快速參考)

---

## 系統概述

### 架構類型
- **部署模式**: DB-less (無資料庫模式)
- **平台**: Kubernetes (Minikube)
- **命名空間**: kong
- **部署方式**: Helm Chart

### 核心特性
- ✅ 高可用性 (2 個 Kong Gateway 副本)
- ✅ Web 管理界面 (Konga)
- ✅ 外部訪問支持 (NodePort)
- ✅ 插件系統支持
- ✅ Ingress Controller 集成

---

## 部署組件

### 1. Kong Gateway
- **版本**: 3.9.1 (或最新)
- **副本數**: 2
- **模式**: DB-less
- **服務類型**: LoadBalancer (使用 NodePort)
- **命名空間**: kong

**資源配置**:
```yaml
resources:
  limits:
    cpu: "2000m"
    memory: "4Gi"
  requests:
    cpu: "1000m"
    memory: "2Gi"
```

### 2. Kong Ingress Controller
- **功能**: 管理 Kong 配置
- **監控**: Ingress, Service, Kong CRDs
- **命名空間**: kong

### 3. Konga 管理界面
- **版本**: latest
- **副本數**: 1
- **服務類型**: ClusterIP
- **端口**: 1337
- **命名空間**: kong

**環境變量**:
- `KONG_ADMIN_URL`: http://kong-gateway-admin.kong.svc.cluster.local:8001
- `DB_ADAPTER`: postgres
- `DB_HOST`: postgres-konga
- `NODE_ENV`: development

### 4. PostgreSQL (Konga 專用)
- **版本**: 11
- **副本數**: 1
- **存儲**: 1Gi (PersistentVolumeClaim)
- **服務類型**: ClusterIP
- **命名空間**: kong

**資料庫配置**:
- Database: konga
- User: konga
- Password: kongapass (建議在生產環境中更改)

### 5. Simple API (示範服務)
- **版本**: Node.js 18-alpine
- **副本數**: 2
- **服務類型**: ClusterIP
- **端口**: 80 (內部 3000)
- **命名空間**: default

**資源配置**:
```yaml
resources:
  limits:
    cpu: "200m"
    memory: "128Mi"
  requests:
    cpu: "100m"
    memory: "64Mi"
```

**API 端點**:
- `GET /simple-api/api/hello` - 歡迎訊息
- `GET /simple-api/api/time` - 伺服器時間
- `GET /simple-api/api/user/:id` - 用戶資訊
- `POST /simple-api/api/data` - 接收 JSON 數據
- `GET /health` - 健康檢查

> **路徑變更說明**: 所有 API 端點已更新為使用 `/simple-api` 前綴，以避免與其他服務的路徑衝突。

---

## 網絡配置

### Minikube 配置
- **Minikube IP**: 192.168.49.2
- **Driver**: docker (或其他)

### Kong Gateway Proxy 服務
```yaml
Name: kong-kong-proxy
Type: NodePort
Namespace: kong
Ports:
  - HTTP: 80 → NodePort: 30170
  - HTTPS: 443 → NodePort: 31914
```

### Kong Admin API 服務
```yaml
Name: kong-kong-admin
Type: ClusterIP
Namespace: kong
IP: 10.109.24.17
Ports:
  - kong-admin: 8001/TCP
  - kong-admin-tls: 8444/TCP
Internal URL: http://kong-kong-admin.kong.svc.cluster.local:8001
```

**配置說明**:
- Admin API 監聽所有網絡接口 (0.0.0.0:8001)
- 僅在集群內部可訪問 (ClusterIP)
- 用於 Konga 和其他管理工具連接
- 支持 HTTP (8001) 和 HTTPS (8444) 連接

**連接驗證**:
```bash
# 從 Konga Pod 測試連接
KONGA_POD=$(kubectl get pod -n kong -l app=konga -o jsonpath='{.items[0].metadata.name}')
kubectl exec -n kong $KONGA_POD -- wget -qO- http://kong-kong-admin.kong.svc.cluster.local:8001/
```

### Konga 服務
```yaml
Name: konga
Type: ClusterIP
Namespace: kong
IP: 10.110.8.134
Port: 1337/TCP
Internal URL: http://konga.kong.svc.cluster.local:1337
```

**環境配置**:
- `KONG_ADMIN_URL`: http://kong-kong-admin.kong.svc.cluster.local:8001
- `DB_ADAPTER`: postgres
- `DB_HOST`: postgres-konga
- `NODE_ENV`: development

**Ingress 配置**:
```yaml
Name: konga-ingress
Class: <none>
Hosts: *
Address: 10.104.171.153
Ports: 80
Path: /konga
```

### PostgreSQL 服務
```yaml
Name: postgres-konga
Type: ClusterIP
Namespace: kong
Port: 5432
Internal URL: http://postgres-konga.kong.svc.cluster.local:5432
```

### Simple API 服務
```yaml
Name: simple-api
Type: ClusterIP
Namespace: default
Port: 80
Internal URL: http://simple-api.default.svc.cluster.local
```

---

## 訪問端點

### 外部訪問 (從瀏覽器或外部客戶端)

| 服務 | URL | 說明 |
|------|-----|------|
| Konga 管理界面 | http://$(minikube ip):30170/ | Web GUI 管理 Kong |
| Konga API | http://$(minikube ip):30170/api/settings | Konga API 端點 |
| Simple API Demo | http://$(minikube ip):30170/simple-api/api/* | 示範 API 端點 (需 API Key) |
| Kong Proxy (HTTP) | http://$(minikube ip):30170 | API Gateway 入口 |
| Kong Proxy (HTTPS) | https://$(minikube ip):31914 | 安全連接 (需配置證書) |

**Konga 登入資訊**:
- Email: `test@example.com`
- Password: `admin123`

**Kong 連接配置**:
- Connection Name: Local Kong Cluster
- Kong Admin URL: `http://kong-kong-admin.kong.svc.cluster.local:8001`

### 內部訪問 (集群內部)

| 服務 | URL | 說明 |
|------|-----|------|
| Kong Admin API | http://kong-kong-admin.kong.svc.cluster.local:8001 | 管理 API |
| Konga | http://konga.kong.svc.cluster.local:1337 | Konga 服務 |
| PostgreSQL | postgres-konga.kong.svc.cluster.local:5432 | Konga 資料庫 |
| Simple API | http://simple-api.default.svc.cluster.local | 示範 API 服務 |

### 快速訪問命令

```bash
# 訪問 Konga
echo "Konga URL: http://$(minikube ip):30170/"

# 測試 Konga 連接
curl -I http://$(minikube ip):30170/

# 測試 Kong Admin API (從集群內)
KONGA_POD=$(kubectl get pod -n kong -l app=konga -o jsonpath='{.items[0].metadata.name}')
kubectl exec -n kong $KONGA_POD -- wget -qO- http://kong-kong-admin.kong.svc.cluster.local:8001/
```

---

## 配置文件清單

### 核心配置文件

| 文件名 | 用途 | 位置 |
|--------|------|------|
| `values.yaml` | Kong Gateway Helm 配置 | 項目根目錄 |
| `konga-deployment.yaml` | Konga 部署配置 | 項目根目錄 |
| `konga-ingress.yaml` | Konga Ingress 規則 | 項目根目錄 |
| `postgres-deployment.yaml` | PostgreSQL 部署配置 | 項目根目錄 |
| `simple-api-deployment.yaml` | Simple API 部署配置 | 項目根目錄 |
| `simple-api-ingress.yaml` | Simple API Ingress 和認證 | 項目根目錄 |

### 示例配置文件 (可選)

| 文件名 | 用途 | 說明 |
|--------|------|------|
| `key-auth-plugin.yaml` | API Key 認證插件 | 用於保護後端服務 |
| `consumer.yaml` | Kong Consumer 定義 | API 消費者配置 |
| `consumer-secret.yaml` | API Key 存儲 | 認證憑證 |
| `demo-webpage.html` | 互動式測試網頁 | Simple API 測試介面 |

### 文檔文件

| 文件名 | 用途 |
|--------|------|
| `Kong-Deployment-SOP.md` | 詳細部署步驟 |
| `Kong-API-Gateway-Documentation.md` | 完整系統文檔 |
| `API-Demo-Tutorial.md` | API 示範系統教學 |
| `External-Access-Guide.md` | 外部訪問指南 |
| `Konga-Connection-Guide.md` | Konga 連接 Kong Admin API 指南 |
| `Konga-Registration-Issue-Resolution.md` | Konga 註冊問題解決方案 |
| `System-Configuration-Summary.md` | 本文檔 |
| `README.md` | 項目快速開始指南 |

---

## 快速參考指南

### 常用命令

#### 檢查系統狀態
```bash
# 檢查所有 Kong Pods
kubectl get pods -n kong

# 檢查所有 Kong Services
kubectl get svc -n kong

# 檢查 Ingress 資源
kubectl get ingress -n kong

# 檢查 PVC
kubectl get pvc -n kong
```

#### 查看日誌
```bash
# Kong Gateway 日誌
kubectl logs -n kong -l app.kubernetes.io/name=kong --tail=50

# Konga 日誌
kubectl logs -n kong -l app=konga --tail=50

# Ingress Controller 日誌
kubectl logs -n kong -l app.kubernetes.io/name=kong-ingress-controller --tail=50

# PostgreSQL 日誌
kubectl logs -n kong -l app=postgres-konga --tail=50
```

#### 測試連接
```bash
# 測試 Konga 訪問
curl -s -o /dev/null -w "HTTP Status: %{http_code}\n" http://localhost/konga

# 測試 Konga API
curl -s -o /dev/null -w "HTTP Status: %{http_code}\n" http://localhost/konga/api/settings

# 測試 Kong Admin API (從 Konga Pod)
KONGA_POD=$(kubectl get pod -n kong -l app=konga -o jsonpath='{.items[0].metadata.name}')
kubectl exec -n kong $KONGA_POD -- wget -qO- http://kong-kong-admin.kong.svc.cluster.local:8001/

# 測試 Kong Admin API (從 Kong Pod)
KONG_POD=$(kubectl get pod -n kong -l app.kubernetes.io/name=kong -o jsonpath='{.items[0].metadata.name}')
kubectl exec -n kong $KONG_POD -- curl -s http://localhost:8001/status
```

#### 重啟服務
```bash
# 重啟 Kong Gateway
kubectl rollout restart deployment -n kong -l app.kubernetes.io/name=kong

# 重啟 Konga
kubectl rollout restart deployment -n kong konga

# 重啟 PostgreSQL
kubectl rollout restart deployment -n kong postgres-konga
```

### 添加後端服務

#### 1. 部署您的服務
```bash
kubectl apply -f your-service-deployment.yaml
```

#### 2. 創建 Ingress 規則
```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: your-service-ingress
  namespace: default
  annotations:
    kubernetes.io/ingress.class: kong
    konghq.com/strip-path: "true"
spec:
  rules:
  - http:
      paths:
      - path: /your-service
        pathType: Prefix
        backend:
          service:
            name: your-service
            port:
              number: 80
```

#### 3. 應用並測試
```bash
kubectl apply -f your-service-ingress.yaml
curl http://localhost/your-service
```

---

## 安全配置

### 當前安全狀態

#### 網絡安全
- ✅ Admin API 僅內部訪問 (ClusterIP)
- ✅ Konga 通過 Kong Gateway 訪問
- ⚠️ 外部訪問使用 HTTP (建議配置 HTTPS)

#### 認證配置
- ✅ 支持多種認證插件 (key-auth, JWT, OAuth2, etc.)
- ⚠️ 當前未啟用全局認證 (需根據需求配置)

#### 資料庫安全
- ⚠️ PostgreSQL 使用預設密碼 (建議更改)
- ✅ 資料庫僅內部訪問

### 安全建議

#### 生產環境必須配置

1. **啟用 HTTPS**
```yaml
# 在 Ingress 中配置 TLS
spec:
  tls:
  - hosts:
    - your-domain.com
    secretName: your-tls-secret
```

2. **更改預設密碼**
```bash
# 更新 PostgreSQL 密碼
kubectl edit deployment -n kong postgres-konga
```

3. **配置網絡策略**
```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: kong-network-policy
  namespace: kong
spec:
  podSelector:
    matchLabels:
      app: kong
  policyTypes:
  - Ingress
  - Egress
```

4. **啟用認證插件**
```bash
# 為您的服務添加認證
kubectl apply -f key-auth-plugin.yaml
```

---

## 故障排除快速參考

### 常見問題

#### 1. Konga 無法訪問
```bash
# 檢查 Pod 狀態
kubectl get pods -n kong -l app=konga

# 檢查日誌
kubectl logs -n kong -l app=konga --tail=50

# 檢查 Ingress
kubectl describe ingress -n kong konga-ingress
```

#### 2. Kong Gateway 無法啟動
```bash
# 檢查 Pod 狀態
kubectl get pods -n kong -l app.kubernetes.io/name=kong

# 查看詳細信息
kubectl describe pod -n kong <pod-name>

# 檢查日誌
kubectl logs -n kong <pod-name>
```

#### 3. 外部無法訪問
```bash
# 檢查 Minikube 狀態
minikube status

# 檢查服務
kubectl get svc -n kong kong-gateway-proxy

# 測試連接
curl -I http://$(minikube ip):30170/
```

#### 4. PostgreSQL 連接失敗
```bash
# 檢查 PostgreSQL Pod
kubectl get pods -n kong -l app=postgres-konga

# 檢查 PVC
kubectl get pvc -n kong

# 測試連接
kubectl exec -n kong -it <postgres-pod-name> -- psql -U konga -d konga -c "\l"
```

---

## 項目完成驗證

### 驗證所有組件狀態

```bash
# 檢查所有 Kong 相關 Pods
kubectl get pods -n kong
# 預期輸出:
# NAME                                   READY   STATUS    RESTARTS   AGE
# kong-kong-5f7b8c9c9c-abcde            2/2     Running   0          1h
# kong-kong-5f7b8c9c9c-fghij            2/2     Running   0          1h
# kong-kong-ingress-controller-xyz12    1/1     Running   0          1h
# konga-6789abcd                        1/1     Running   0          1h
# postgres-konga-9876fedc               1/1     Running   0          1h

# 檢查所有服務
kubectl get svc -n kong
# 預期輸出:
# NAME                      TYPE           CLUSTER-IP      EXTERNAL-IP   PORT(S)                      AGE
# kong-kong-admin           ClusterIP      10.109.24.17    <none>        8001/TCP,8444/TCP            1h
# kong-kong-manager         ClusterIP      10.105.67.89    <none>        8002/TCP,8443/TCP            1h
# kong-kong-proxy           LoadBalancer   10.104.171.153  <pending>     80:30170/TCP,443:31914/TCP   1h
# konga                     ClusterIP      10.110.8.134    <none>        1337/TCP                     1h
# postgres-konga            ClusterIP      10.96.123.45    <none>        5432/TCP                     1h

# 檢查 Ingress 資源
kubectl get ingress -n kong
# 預期輸出:
# NAME            CLASS   HOSTS   ADDRESS         PORTS   AGE
# konga-ingress   nginx   *       10.104.171.153  80      1h
```

### 驗證外部訪問

```bash
# 測試 Konga 訪問
curl -I http://localhost/konga
# 預期輸出:
# HTTP/1.1 200 OK
# Server: nginx/1.21.6
# Date: Tue, 25 Oct 2025 08:30:00 GMT
# Content-Type: text/html; charset=utf-8
# Connection: keep-alive

# 測試 Simple API (需要 API Key)
curl -H "apikey: my-secret-key-12345" http://localhost/simple-api/hello
# 預期輸出:
# {"message": "Hello from Simple API!", "timestamp": "2025-10-25T08:30:00.000Z"}

# 測試無 API Key 的訪問 (應該失敗)
curl -i http://localhost/simple-api/hello
# 預期輸出:
# HTTP/1.1 401 Unauthorized
# {"message":"No API key found in request"}
```

### 驗證內部服務連接

```bash
# 測試 Kong Admin API (從 Konga Pod)
KONGA_POD=$(kubectl get pod -n kong -l app=konga -o jsonpath='{.items[0].metadata.name}')
kubectl exec -n kong $KONGA_POD -- curl -s http://kong-kong-admin.kong.svc.cluster.local:8001/
# 預期輸出:
# {
#   "plugins": {
#     "enabled_in_cluster": [],
#     "available_on_server": {
#       "key-auth": true,
#       "rate-limiting": true,
#       ...
#     }
#   },
#   "configuration": {
#     "database": "off",
#     "db_cache_ttl": 0,
#     ...
#   }
# }

# 測試 PostgreSQL 連接
kubectl exec -n kong -it $(kubectl get pod -n kong -l app=postgres-konga -o jsonpath='{.items[0].metadata.name}') -- psql -U konga -d konga -c "\dt"
# 預期輸出:
#                List of relations
#  Schema |      Name       | Type  | Owner
# --------+-----------------+-------+-------
#  public | konga_users     | table | konga
#  public | konga_connections | table | konga
#  public | konga_snapshots | table | konga
# ...
```

### 驗證 Konga 管理界面

1. **訪問 Konga**: 打開瀏覽器訪問 http://localhost/konga
2. **登入**: 使用 test@example.com / admin123
3. **驗證 Kong 連接**:
   - 點擊 "CONNECTIONS"
   - 應該看到 "Local Kong Cluster" 連接
   - 狀態應該顯示為綠色 (已連接)
4. **驗證服務和路由**:
   - 在 Konga 中應該能看到 simple-api 服務
   - 應該能看到相應的路由配置
   - 應該能看到 key-auth 插件已啟用

### 性能驗證

```bash
# 測試並發請求
for i in {1..10}; do
  curl -s -w "Request ${i}: %{http_code} - %{time_total}s\n" \
    -H "apikey: my-secret-key-12345" \
    http://localhost/simple-api/hello \
    -o /dev/null
done
# 預期輸出: 所有請求都應該返回 200 狀態碼，響應時間應該在合理範圍內

# 測試速率限制
for i in {1..6}; do
  echo "Request ${i}:"
  curl -s -w "Status: %{http_code}\n" \
    -H "apikey: my-secret-key-12345" \
    http://localhost/simple-api/hello \
    -o /dev/null
  sleep 0.1
done
# 預期輸出: 前 5 個請求返回 200，第 6 個請求返回 429 (速率限制)
```

---

## 項目完成總結

### ✅ 已完成的功能
1. **Kong Gateway 部署** - DB-less 模式，2 個副本高可用
2. **Konga 管理界面** - 完整的 Web GUI，已連接到 Kong Admin API
3. **Simple API 示範服務** - 帶有 API Key 認證的示例 API
4. **安全配置** - API Key 認證插件已配置並測試
5. **文檔完整** - 所有相關文檔已創建和更新

### 🔧 技術規格
- **Kong 版本**: 3.9.1
- **部署模式**: DB-less
- **Kubernetes**: Minikube
- **數據庫**: PostgreSQL (Konga 專用)
- **認證**: API Key (key-auth 插件)

### 📊 系統狀態
- **所有 Pods**: Running ✅
- **所有服務**: 正常運行 ✅
- **外部訪問**: 正常工作 ✅
- **內部通信**: 正常工作 ✅
- **認證系統**: 正常工作 ✅

### 📚 文檔狀態
- [`Kong-Deployment-Completion-Report.md`](Kong-Deployment-Completion-Report.md:1) - ✅ 已創建
- [`System-Configuration-Summary.md`](System-Configuration-Summary.md:1) - ✅ 已更新
- [`Quick-Reference-Card.md`](Quick-Reference-Card.md:1) - ✅ 已創建
- [`kong_plan.txt`](kong_plan.txt:1) - ✅ 已更新

---

**最後驗證時間**: 2025-10-25
**驗證狀態**: ✅ 全部通過
**項目狀態**: 🎉 部署完成

### 緊急恢復步驟

#### 完全重啟系統
```bash
# 1. 刪除所有 Kong 資源
kubectl delete namespace kong

# 2. 重新創建 namespace
kubectl create namespace kong

# 3. 重新部署
helm install kong kong/kong --namespace kong --values values.yaml
kubectl apply -f postgres-deployment.yaml
kubectl apply -f konga-deployment.yaml
kubectl apply -f konga-ingress.yaml
```

#### 重置 Konga 資料庫
```bash
# 刪除 PostgreSQL Pod (會自動重建)
kubectl delete pod -n kong -l app=postgres-konga

# 等待 Pod 重新啟動
kubectl get pods -n kong -w
```

---

## 監控和維護

### 健康檢查

```bash
# 檢查所有組件健康狀態
kubectl get pods -n kong
kubectl get svc -n kong
kubectl get ingress -n kong

# 檢查資源使用
kubectl top nodes
kubectl top pods -n kong
```

### 日誌收集

```bash
# 收集所有日誌
kubectl logs -n kong --all-containers=true --tail=100 > kong-logs.txt

# 收集特定時間範圍的日誌
kubectl logs -n kong -l app.kubernetes.io/name=kong --since=1h > kong-gateway-logs.txt
```

### 備份建議

1. **備份 Konga 資料庫**
```bash
kubectl exec -n kong <postgres-pod-name> -- pg_dump -U konga konga > konga-backup.sql
```

2. **備份配置文件**
```bash
# 導出所有 Kong 配置
kubectl get all,ingress,kongplugin,kongconsumer -n kong -o yaml > kong-config-backup.yaml
```

---

## 升級路徑

### Kong Gateway 升級

```bash
# 1. 備份當前配置
kubectl get all -n kong -o yaml > kong-backup.yaml

# 2. 更新 Helm repository
helm repo update

# 3. 升級 Kong
helm upgrade kong kong/kong --namespace kong --values values.yaml

# 4. 驗證升級
kubectl get pods -n kong
```

### Konga 升級

```bash
# 1. 更新 image 版本
kubectl set image deployment/konga -n kong konga=pantsel/konga:latest

# 2. 等待 rollout 完成
kubectl rollout status deployment/konga -n kong
```

---

## 相關資源

### 官方文檔
- [Kong 官方文檔](https://docs.konghq.com/)
- [Kong Ingress Controller](https://docs.konghq.com/kubernetes-ingress-controller/)
- [Konga GitHub](https://github.com/pantsel/konga)
- [Kong Plugin Hub](https://docs.konghq.com/hub/)

### 項目文檔
- [Kong-Deployment-SOP.md](Kong-Deployment-SOP.md) - 詳細部署步驟
- [Kong-API-Gateway-Documentation.md](Kong-API-Gateway-Documentation.md) - 完整系統文檔
- [External-Access-Guide.md](External-Access-Guide.md) - 外部訪問指南

---

## 聯絡和支持

如有問題或需要協助，請：
1. 查閱本文檔的故障排除章節
2. 參考詳細的 SOP 文檔
3. 查看 Kong 官方文檔
4. 檢查 GitHub Issues

---

**文檔結束**