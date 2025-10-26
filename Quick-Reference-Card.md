# Kong API Gateway 快速參考手冊

## 常用命令

### 檢查服務狀態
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

### 查看日誌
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

### 測試連接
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

### 重啟服務
```bash
# 重啟 Kong Gateway
kubectl rollout restart deployment -n kong -l app.kubernetes.io/name=kong

# 重啟 Konga
kubectl rollout restart deployment -n kong konga

# 重啟 PostgreSQL
kubectl rollout restart deployment -n kong postgres-konga
```

## 訪問地址

| 服務 | 地址 | 用途 |
|------|------|------|
| Konga GUI | http://$(minikube ip):30170/ | 管理 Kong |
| Simple API | http://$(minikube ip):30170/simple-api | 示範 API |
| Kong Proxy (HTTP) | http://localhost:30170 | 直接代理訪問 |
| Kong Proxy (HTTPS) | https://localhost:31914 | 安全代理訪問 |

## 登入憑證

| 服務 | 用戶名/Email | 密碼/Key |
|------|-------------|----------|
| Konga | test@example.com | admin123 |
| Simple API | - | my-super-secret-key |

## 重要配置文件

### Kong 配置
- [`kong-values.yaml`](kong-values.yaml:1) - Kong Helm 配置

### Konga 配置
- [`konga-deployment.yaml`](konga-deployment.yaml:1) - Konga 部署
- [`postgres-deployment.yaml`](postgres-deployment.yaml:1) - PostgreSQL 數據庫
- [`konga-ingress.yaml`](konga-ingress.yaml:1) - Konga Ingress

### API 服務配置
- [`simple-api-deployment.yaml`](simple-api-deployment.yaml:1) - Simple API 服務
- [`simple-api-ingress.yaml`](simple-api-ingress.yaml:1) - API Ingress

### 安全配置
- [`key-auth-plugin.yaml`](key-auth-plugin.yaml:1) - API Key 認證插件
- [`consumer.yaml`](consumer.yaml:1) - API 消費者
- [`consumer-secret.yaml`](consumer-secret.yaml:1) - API Key 密鑰

## 快速測試命令

### 測試 API 訪問
```bash
# 使用 API Key 訪問 Simple API
curl -H "apikey: my-super-secret-key" http://$(minikube ip):30170/simple-api/api/hello

# 測試無 API Key 的訪問 (應該失敗)
curl -i http://$(minikube ip):30170/simple-api/api/hello

# 測試速率限制
for i in {1..6}; do
  echo "Request ${i}:"
  curl -s -w "Status: %{http_code}\n" \
    -H "apikey: my-super-secret-key" \
    http://$(minikube ip):30170/simple-api/api/hello \
    -o /dev/null
  sleep 0.1
done
```

### 測試 Konga 連接
```bash
# 測試 Konga 訪問
curl -I http://$(minikube ip):30170/

# 測試 Konga API
curl http://$(minikube ip):30170/api/settings

# 測試 Kong Admin API (從集群內)
KONGA_POD=$(kubectl get pod -n kong -l app=konga -o jsonpath='{.items[0].metadata.name}')
kubectl exec -n kong $KONGA_POD -- curl -s http://kong-kong-admin.kong.svc.cluster.local:8001/
```

## 故障排除

### 常見問題和解決方案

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

## 系統信息

### Kubernetes 配置
- **命名空間**: kong
- **Kong 版本**: 3.9.1
- **部署模式**: DB-less
- **副本數**: 2 (Kong Gateway)

### 網絡配置
- **Minikube IP**: 192.168.49.2
- **Kong Admin API**: http://kong-kong-admin.kong.svc.cluster.local:8001
- **Konga 服務**: http://konga.kong.svc.cluster.local:1337
- **PostgreSQL**: postgres-konga.kong.svc.cluster.local:5432

### 端口映射
- **Kong Proxy HTTP**: 80 → 30170
- **Kong Proxy HTTPS**: 443 → 31914
- **Konga UI**: 1337 → 80 (通過 Ingress)

## 文檔參考

### 主要文檔
- [`Kong-Deployment-Completion-Report.md`](Kong-Deployment-Completion-Report.md:1) - 項目完成報告
- [`System-Configuration-Summary.md`](System-Configuration-Summary.md:1) - 系統配置摘要
- [`kong_plan.txt`](kong_plan.txt:1) - 原始計劃文件

### 操作指南
- [`Konga-Connection-Guide.md`](Konga-Connection-Guide.md:1) - Konga 連接指南
- [`External-Access-Guide.md`](External-Access-Guide.md:1) - 外部訪問指南
- [`Konga-Registration-Issue-Resolution.md`](Konga-Registration-Issue-Resolution.md:1) - 問題解決記錄

---

**快速參考版本**: 1.0  
**最後更新**: 2025-10-25  
**適用於**: Kong API Gateway v3.9.1