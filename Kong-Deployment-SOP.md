# Kong API Gateway 部署標準作業程序 (SOP)

## 目錄
1. [準備工作階段](#準備工作階段) - 環境檢查和工具安裝
2. [基礎設置階段](#基礎設置階段) - Repository 和 Namespace 設置
3. [Kong 部署階段](#kong-部署階段) - CRDs 和 Gateway 安裝
4. [管理工具階段](#管理工具階段) - Konga GUI 部署和 Ingress 配置
5. [安全設置階段](#安全設置階段) - API Key 認證配置
6. [測試驗證階段](#測試驗證階段) - 功能測試和驗證
7. [故障排除階段](#故障排除階段) - 常見問題和解決方案
8. [外部訪問配置階段](#8-外部訪問配置階段) - 外部網絡訪問配置和安全
9. [總結](#9-總結) - 部署完成和後續步驟

---

## 準備工作階段

### 1.1 環境檢查

**目的**: 確保 Kubernetes 環境已準備就緒並且可以正常工作。

**命令指令**:
```bash
# 檢查 Kubernetes 集群狀態
kubectl cluster-info

# 檢查節點狀態
kubectl get nodes

# 檢查集群資源使用情況
kubectl top nodes
```

**預期輸出結果**:
- `cluster-info` 應顯示控制平面和核心服務的 URL
- `get nodes` 應顯示所有節點處於 `Ready` 狀態
- `top nodes` 應顯示節點的 CPU 和記憶體使用情況

**注意事項和提示**:
- 確保您有足夠的權限在集群中創建資源
- 建議至少有 2 個 CPU 和 4GB 記憶體可用於 Kong 部署
- 如果使用雲端 Kubernetes 服務，確保 LoadBalancer 功能已啟用

**驗證方法**:
```bash
# 創建測試 Pod 來驗證集群功能
kubectl run test-pod --image=nginx --restart=Never --port=80
kubectl get pod test-pod
kubectl delete pod test-pod
```

### 1.2 工具安裝

**目的**: 安裝部署 Kong 所需的工具。

**命令指令**:
```bash
# 檢查 kubectl 版本
kubectl version --client

# 安裝 Helm (如果尚未安裝)
curl https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash

# 驗證 Helm 安裝
helm version

# 添加 Kong Helm Repository
helm repo add kong https://charts.konghq.com
helm repo update
```

**預期輸出結果**:
- kubectl 和 helm 應顯示版本信息
- `helm repo update` 應成功更新倉庫列表

**注意事項和提示**:
- 確保 Helm 版本為 3.x 或更高版本
- 如果在企業環境中，可能需要配置代理才能訪問外部倉庫
- 可以使用 `helm search repo kong` 查看可用的 Kong 圖表版本

**驗證方法**:
```bash
# 列出 Kong Helm 圖表
helm search repo kong/kong
```

---

## 基礎設置階段

### 2.1 創建 Namespace

**目的**: 為 Kong 組件創建專用的命名空間。

**命令指令**:
```bash
# 創建 kong 命名空間
kubectl create namespace kong

# 驗證命名空間創建
kubectl get namespace kong
```

**預期輸出結果**:
```
NAME   STATUS   AGE
kong   Active   5s
```

**注意事項和提示**:
- 使用專用命名空間有助於資源管理和權限控制
- 確保所有後續的 Kong 相關資源都部署在此命名空間中

**驗證方法**:
```bash
# 查看所有命名空間
kubectl get namespaces
```

### 2.2 安裝 Kong CRDs

**目的**: 安裝 Kong 自定義資源定義 (CRDs)，這是 Kong Ingress Controller 的基礎。

**命令指令**:
```bash
# 安裝 Kong CRDs
kubectl apply -f https://raw.githubusercontent.com/Kong/kubernetes-ingress-controller/main/deploy/single/all-in-one-dbless.yaml

# 驗證 CRDs 安裝
kubectl get crd | grep kong
```

**預期輸出結果**:
```
kongconsumers.configuration.konghq.com          2023-xx-xxTxx:xx:xxZ
kongplugins.configuration.konghq.com            2023-xx-xxTxx:xx:xxZ
tcpingresses.configuration.konghq.com           2023-xx-xxTxx:xx:xxZ
```

**注意事項和提示**:
- CRDs 安裝可能需要幾分鐘時間才能完全生效
- 如果遇到網絡問題，可以手動下載 YAML 文件並本地應用
- 確保 CRDs 版本與後續安裝的 Kong 版本兼容

**驗證方法**:
```bash
# 檢查 CRDs 詳細信息
kubectl describe crd kongconsumers.configuration.konghq.com
```

---

## Kong 部署階段

### 3.1 創建 Kong 配置文件

**目的**: 創建 Kong Gateway 的 Helm 配置文件，採用 DB-less 模式。

**操作步驟**:
1. 創建 `values.yaml` 文件，內容如下：

```yaml
# values.yaml for Kong Gateway DB-less deployment

# Create a dedicated namespace for Kong resources
namespace: kong

# Ingress Controller settings
ingressController:
  # Install CRDs separately for better lifecycle management
  installCRDs: false
  # Enable the ingress controller
  enabled: true

# Gateway settings for Kong Gateway
gateway:
  # Enable DB-less mode for cloud-native architecture
  env:
    database: "off"
  
  # Proxy service configuration - exposed externally
  proxy:
    # Use LoadBalancer for external access
    type: LoadBalancer
    # Enable HTTP and HTTPS ports
    http:
      enabled: true
    tls:
      enabled: true
    # Resource limits and requests for production
    resources:
      limits:
        cpu: "1000m"
        memory: "2Gi"
      requests:
        cpu: "500m"
        memory: "1Gi"
  
  # Admin API configuration - internal only for security
  admin:
    # Enable Admin API for management tools
    enabled: true
    # Keep internal with ClusterIP for security
    type: ClusterIP
    # Resource limits and requests
    resources:
      limits:
        cpu: "500m"
        memory: "1Gi"
      requests:
        cpu: "250m"
        memory: "512Mi"
  
  # Main deployment settings
  deployment:
    # Resource limits and requests for the main gateway container
    resources:
      limits:
        cpu: "2000m"
        memory: "4Gi"
      requests:
        cpu: "1000m"
        memory: "2Gi"
    # Set replicas for high availability
    replicas: 2
  
  # Service account configuration
  serviceAccount:
    create: true

# Additional settings for enterprise features (if needed)
enterprise:
  enabled: false

# Plugin configuration
plugins:
  enabled: true
  config:
    # Include bundled plugins
    bundled: ssl,redis,hmac,jwt,key-auth,acl,basic-auth,cors,oauth2,request-size-limiting,rate-limiting,request-transformer,response-transformer

# Logging configuration
env:
  log_level: "info"
  # Additional environment variables for DB-less mode
  anonymous_reports: "off"
```

**注意事項和提示**:
- 此配置採用 DB-less 模式，不需要外部資料庫
- Admin API 僅在集群內部可訪問，增強安全性
- 根據實際需求調整資源限制和請求

### 3.2 安裝 Kong Gateway

**目的**: 使用 Helm 安裝 Kong Gateway。

**命令指令**:
```bash
# 安裝 Kong Gateway
helm install kong kong/kong --namespace kong --values kong-values.yaml

# 檢查安裝狀態
kubectl get pods -n kong

# 檢查服務狀態
kubectl get svc -n kong
```

**預期輸出結果**:
```
NAME                                READY   STATUS    RESTARTS   AGE
kong-gateway-5f7d8c9c9f-abcde       1/1     Running   0          2m
kong-gateway-5f7d8c9c9f-fghij       1/1     Running   0          2m
kong-ingress-controller-7d8b9c6e5a-klmno   1/1     Running   0          2m

NAME                       TYPE           CLUSTER-IP      EXTERNAL-IP     PORT(S)                      AGE
kong-gateway-admin         ClusterIP      10.96.123.45   <none>          8001/TCP                     2m
kong-kong-proxy         NodePort    10.104.171.153   <none>   80:30170/TCP,443:31914/TCP   2m
kong-ingress-controller    ClusterIP      10.96.345.67   <none>          8000/TCP                     2m
```

**注意事項和提示**:
- LoadBalancer 類型的服務可能需要幾分鐘才能獲得外部 IP
- 如果使用本地 Kubernetes 集群，可能需要使用 NodePort 或 MetalLB
- 確保所有 Pod 都處於 `Running` 狀態

**驗證方法**:
```bash
# 檢查 Kong Pod 日誌
kubectl logs -n kong -l app.kubernetes.io/name=kong

# 測試 Admin API 內部訪問
kubectl run test-pod --image=curlimages/curl -it --rm --restart=Never -- \
  curl http://kong-gateway-admin.kong.svc.cluster.local:8001/services
```

---

## 管理工具階段

### 4.1 部署 PostgreSQL 資料庫

**目的**: 為 Konga 管理界面部署 PostgreSQL 資料庫。

**操作步驟**:
1. 創建 `postgres-deployment.yaml` 文件：

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: postgres-konga
  namespace: kong
  labels:
    app: postgres-konga
spec:
  replicas: 1
  selector:
    matchLabels:
      app: postgres-konga
  template:
    metadata:
      labels:
        app: postgres-konga
    spec:
      containers:
      - name: postgres
        image: postgres:11
        env:
        - name: POSTGRES_DB
          value: "konga"
        - name: POSTGRES_USER
          value: "konga"
        - name: POSTGRES_PASSWORD
          value: "kongapass"
        ports:
        - containerPort: 5432
        volumeMounts:
        - name: postgres-storage
          mountPath: /var/lib/postgresql/data
      volumes:
      - name: postgres-storage
        persistentVolumeClaim:
          claimName: postgres-pvc
---
apiVersion: v1
kind: Service
metadata:
  name: postgres-konga
  namespace: kong
spec:
  type: ClusterIP
  selector:
    app: postgres-konga
  ports:
  - port: 5432
    targetPort: 5432
---
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: postgres-pvc
  namespace: kong
spec:
  accessModes:
    - ReadWriteOnce
  resources:
    requests:
      storage: 1Gi
```

**命令指令**:
```bash
# 部署 PostgreSQL
kubectl apply -f postgres-deployment.yaml

# 檢查部署狀態
kubectl get pods -n kong -l app=postgres-konga
kubectl get pvc -n kong
```

**預期輸出結果**:
```
NAME                               READY   STATUS    RESTARTS   AGE
postgres-konga-7d8b9c6e5a-abcde    1/1     Running   0          1m

NAME             STATUS   VOLUME                                     CAPACITY   ACCESS MODES   STORAGECLASS   AGE
postgres-pvc     Bound    pvc-12345678-1234-1234-1234-123456789012   1Gi        RWO            standard       1m
```

**注意事項和提示**:
- 確保集群中有可用的存儲類別 (StorageClass)
- 在生產環境中，建議使用更強的密碼
- 可以根據需要調整存儲大小

**驗證方法**:
```bash
# 檢查 PostgreSQL 連接
kubectl exec -n kong -it postgres-konga-7d8b9c6e5a-abcde -- psql -U konga -d konga -c "\l"
```

### 4.2 部署 Konga 管理界面

**目的**: 部署 Konga GUI 用於管理 Kong Gateway。

**操作步驟**:
1. 創建 `konga-deployment.yaml` 文件：

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: konga
  namespace: kong
  labels:
    app: konga
spec:
  replicas: 1
  selector:
    matchLabels:
      app: konga
  template:
    metadata:
      labels:
        app: konga
    spec:
      containers:
      - name: konga
        image: pantsel/konga:latest
        env:
        # Konga connection to Kong Admin API
        - name: KONG_ADMIN_URL
          value: "http://kong-gateway-admin.kong.svc.cluster.local:8001"
        # PostgreSQL database configuration
        - name: DB_ADAPTER
          value: "postgres"
        - name: DB_HOST
          value: "postgres-konga"
        - name: DB_PORT
          value: "5432"
        - name: DB_DATABASE
          value: "konga"
        - name: DB_USER
          value: "konga"
        - name: DB_PASSWORD
          value: "kongapass"
        # Node environment
        - name: NODE_ENV
          value: "development"
        ports:
        - name: konga-ui
          containerPort: 1337
          protocol: TCP
        # Wait for PostgreSQL to be ready before starting Konga
        readinessProbe:
          httpGet:
            path: /
            port: 1337
          initialDelaySeconds: 30
          periodSeconds: 10
        livenessProbe:
          httpGet:
            path: /
            port: 1337
          initialDelaySeconds: 60
          periodSeconds: 30
---
apiVersion: v1
kind: Service
metadata:
  name: konga
  namespace: kong
spec:
  type: ClusterIP
  selector:
    app: konga
  ports:
  - protocol: TCP
    port: 1337
    targetPort: 1337
```

**命令指令**:
```bash
# 部署 Konga
kubectl apply -f konga-deployment.yaml

# 檢查部署狀態
kubectl get pods -n kong -l app=konga
kubectl get svc -n kong konga
```

**預期輸出結果**:
```
NAME                      READY   STATUS    RESTARTS   AGE
konga-7d8b9c6e5a-abcde    1/1     Running   0          2m

NAME    TYPE        CLUSTER-IP      EXTERNAL-IP   PORT(S)    AGE
konga   ClusterIP   10.96.456.78   <none>        1337/TCP   2m
```

**注意事項和提示**:
- Konga 需要一些時間來初始化資料庫
- 確保 PostgreSQL 已完全啟動後再部署 Konga
- 在生產環境中，建議將 NODE_ENV 設置為 "production"

**驗證方法**:
```bash
# 檢查 Konga 日誌
kubectl logs -n kong -l app=konga

# 使用 port-forward 訪問 Konga UI
kubectl port-forward -n kong svc/konga 1337:1337
# 然後在瀏覽器中訪問 http://localhost:1337
```

### 4.3 配置 Konga Ingress 訪問

**目的**: 創建 Konga 的 Ingress 規則，使 Konga GUI 可以通過 Kong Gateway 從外部訪問。

**操作步驟**:
1. 創建 `konga-ingress.yaml` 文件：

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: konga-ingress
  namespace: kong
  annotations:
    kubernetes.io/ingress.class: "kong"
    konghq.com/strip-path: "true"
    # 可選：如果需要添加認證，可以啟用 key-auth 插件
    # konghq.com/plugins: key-auth
spec:
  rules:
  - host: konga.local
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: konga
            port:
              number: 1337
```

**命令指令**:
```bash
# 部署 Konga Ingress
kubectl apply -f konga-ingress.yaml

# 檢查 Ingress 狀態
kubectl get ingress -n kong konga-ingress

# 檢查 Kong Gateway 服務獲取外部訪問端口
kubectl get svc -n kong kong-gateway-proxy
```

**預期輸出結果**:
```
NAME            CLASS    HOSTS         ADDRESS   PORTS   AGE
konga-ingress   <none>   konga.local             80      10s

NAME                                 TYPE           CLUSTER-IP       EXTERNAL-IP   PORT(S)                         AGE
kong-gateway-proxy                   LoadBalancer   10.107.55.89     <pending>     80:30206/TCP,443:31263/TCP      43m
```

**注意事項和提示**:
- `kubernetes.io/ingress.class: "kong"` 註解確保 Kong Ingress Controller 處理此 Ingress
- `konga.local` 是示例主機名，可以根據需要修改為實際域名
- 在生產環境中，建議使用實際域名並配置 DNS
- 如果使用 LoadBalancer，記錄外部 IP 和端口用於外部訪問

**驗證方法**:
```bash
# 獲取 Kong Gateway 的外部訪問地址
export KONG_IP=$(kubectl get nodes -o jsonpath='{.items[0].status.addresses[?(@.type=="InternalIP")].address}')
export KONG_PORT=$(kubectl get svc -n kong kong-gateway-proxy -o jsonpath='{.spec.ports[?(@.port==80)].nodePort}')

# 測試通過 Kong Gateway 訪問 Konga
curl -H "Host: konga.local" http://$KONG_IP:$KONG_PORT/ -v

# 測試訪問註冊頁面
curl -H "Host: konga.local" http://$KONG_IP:$KONG_PORT/register -v
```

**預期測試結果**:
```
*   Trying 192.168.49.2:30206...
* Connected to 192.168.49.2 (192.168.49.2) port 30206
> GET / HTTP/1.1
> Host: konga.local
> User-Agent: curl/8.5.0
> Accept: */*
>
< HTTP/1.1 302 Found
< Content-Type: text/plain; charset=UTF-8
< Content-Length: 31
< Connection: keep-alive
< X-Powered-By: Sails <sailsjs.org>
< Location: /register
< Vary: Accept
< Date: Sat, 25 Oct 2025 05:56:49 GMT
< Server: kong/3.9.1
< X-Kong-Upstream-Latency: 39
< X-Kong-Proxy-Latency: 4
< Via: 1.1 kong/3.9.1
< X-Kong-Request-Id: 7b8268587be7f7042c2000703a3c312b
<
Found. Redirecting to /register
```

**外部訪問方式**:
1. **通過瀏覽器訪問**:
   - 在本地 `/etc/hosts` 文件中添加: `192.168.49.2 konga.local`
   - 然後訪問: `http://konga.local:30206`

2. **通過 curl 測試**:
   ```bash
   curl -H "Host: konga.local" http://192.168.49.2:30206/
   ```

3. **通過 port-forward (臨時訪問)**:
   ```bash
   kubectl port-forward -n kong svc/konga 1337:1337
   # 然後訪問 http://localhost:1337
   ```

---

## 安全設置階段

### 5.1 創建 Kong Plugin

**目的**: 創建一個 Key Authentication 插件，用於保護 API 訪問。

**操作步驟**:
1. 創建 `key-auth-plugin.yaml` 文件：

```yaml
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: key-auth-plugin
  namespace: default
plugin: key-auth
```

**命令指令**:
```bash
# 創建 Key Authentication 插件
kubectl apply -f key-auth-plugin.yaml

# 驗證插件創建
kubectl get kongplugin key-auth-plugin -n default
```

**預期輸出結果**:
```
NAME              PLUGIN      AGE
key-auth-plugin   key-auth    10s
```

**注意事項和提示**:
- 插件必須與要保護的服務在同一命名空間中
- 可以通過 Ingress 註解將插件應用到特定服務
- key-auth 插件要求客戶端在請求中提供 API 密鑰

**驗證方法**:
```bash
# 檢查插件詳細信息
kubectl describe kongplugin key-auth-plugin -n default
```

**注意事項和提示**:
- 此插件可用於保護您自己的後端服務
- 插件必須與要保護的服務在同一命名空間中
- 可以通過 Ingress 註解將插件應用到特定服務

---

### 5.2 創建 API Key Secret

**目的**: 創建存儲 API 密鑰的 Secret。

**操作步驟**:
1. 創建 `consumer-secret.yaml` 文件：

```yaml
apiVersion: v1
kind: Secret
metadata:
  name: my-user-key
  namespace: default
  labels:
    konghq.com/credential: key-auth
stringData:
  key: my-super-secret-key
```

**命令指令**:
```bash
# 創建 API Key Secret
kubectl apply -f consumer-secret.yaml

# 驗證 Secret 創建
kubectl get secret my-user-key
```

**預期輸出結果**:
```
NAME          TYPE     DATA   AGE
my-user-key   Opaque   1      10s
```

**注意事項和提示**:
- 在生產環境中，使用更強的密鑰
- `konghq.com/credential: key-auth` 標籤是必需的，讓 Kong 識別這是一個認證憑證
- 可以使用 `kubectl create secret` 命令從文件或環境變量創建 Secret

**驗證方法**:
```bash
# 檢查 Secret 詳細信息
kubectl describe secret my-user-key
```

### 5.3 創建 Kong Consumer

**目的**: 創建一個 Kong Consumer，並將 API 密鑰關聯到該 Consumer。

**操作步驟**:
1. 創建 `consumer.yaml` 文件：

```yaml
apiVersion: configuration.konghq.com/v1
kind: KongConsumer
metadata:
  name: my-user
  namespace: default
  annotations:
    kubernetes.io/ingress.class: kong
username: my-user
credentials:
  - my-user-key
```

**命令指令**:
```bash
# 創建 Kong Consumer
kubectl apply -f consumer.yaml

# 驗證 Consumer 創建
kubectl get kongconsumer my-user
```

**預期輸出結果**:
```
NAME      USERNAME   AGE
my-user   my-user   10s
```

**注意事項和提示**:
- Consumer 必須與要保護的服務在同一命名空間中
- `credentials` 字段引用之前創建的 Secret
- 可以為一個 Consumer 關聯多個憑證

**驗證方法**:
```bash
# 檢查 Consumer 詳細信息
kubectl describe kongconsumer my-user

# 檢查 Kong Admin API 中的 Consumer
kubectl run test-pod --image=curlimages/curl -it --rm --restart=Never -- \
  curl http://kong-gateway-admin.kong.svc.cluster.local:8001/consumers
```

## 6. 示範 API 部署階段

### 6.1 部署 Simple API 服務

**目的**: 部署一個示範 API 服務，用於測試 Kong Gateway 的功能。

**操作步驟**:
1. 創建 `simple-api-deployment.yaml` 文件（已提供）

**命令指令**:
```bash
# 部署 Simple API 服務
kubectl apply -f simple-api-deployment.yaml

# 檢查部署狀態
kubectl get pods -n default -l app=simple-api
kubectl get svc -n default simple-api
```

**預期輸出結果**:
```
NAME                          READY   STATUS    RESTARTS   AGE
simple-api-7d8b9c6e5a-abcde   1/1     Running   0          30s
simple-api-7d8b9c6e5a-fghij   1/1     Running   0          30s

NAME         TYPE        CLUSTER-IP      EXTERNAL-IP   PORT(S)   AGE
simple-api   ClusterIP   10.96.123.45   <none>        80/TCP    30s
```

**注意事項和提示**:
- Simple API 是一個 Node.js 應用，提供多個 RESTful API 端點
- 部署包含 2 個副本用於高可用性
- 服務使用 ClusterIP 類型，僅在集群內部可訪問
- 通過 Kong Gateway 對外提供訪問

**驗證方法**:
```bash
# 檢查 Pod 日誌
kubectl logs -n default -l app=simple-api --tail=20

# 測試內部訪問（從集群內）
kubectl run test-pod --image=curlimages/curl -it --rm --restart=Never -- \
  curl http://simple-api.default.svc.cluster.local/health
```

### 6.2 配置 Simple API Ingress

> **路徑變更說明**: 為了避免與 Konga 管理 API 或其他服務的路徑衝突，所有 Simple API 的 Ingress 規則都配置在 `/simple-api` 路徑下。因此，所有 API 端點都必須以 `/simple-api/api/*` 的形式訪問。

**目的**: 配置 Kong Ingress 規則和 API Key 認證，使 Simple API 可以通過 Kong Gateway 訪問。

**操作步驟**:
1. 創建 `simple-api-ingress.yaml` 文件（已提供）

**命令指令**:
```bash
# 部署 Ingress 和認證插件
kubectl apply -f simple-api-ingress.yaml

# 驗證 Ingress 創建
kubectl get ingress -n default simple-api-ingress
kubectl get kongplugin -n default simple-api-key-auth
```

**預期輸出結果**:
```
NAME                 CLASS   HOSTS   ADDRESS   PORTS   AGE
simple-api-ingress   kong    *                 80      10s

NAME                   PLUGIN-TYPE   AGE
simple-api-key-auth    key-auth      10s
```

**注意事項和提示**:
- Ingress 配置了 `/api` 路徑前綴
- 使用 `simple-api-key-auth` 插件保護 API
- API Key 可以通過 Header (`apikey`) 或 Query Parameter (`apikey`) 傳遞
- `strip-path` 設置為 `false`，保留完整路徑

**驗證方法**:
```bash
# 檢查 Ingress 詳細信息
kubectl describe ingress -n default simple-api-ingress

# 檢查插件配置
kubectl describe kongplugin -n default simple-api-key-auth
```

### 6.3 測試 Simple API 訪問

**目的**: 驗證 Simple API 可以通過 Kong Gateway 正常訪問。

**命令指令**:
```bash
# 獲取 Kong Gateway 訪問信息
export KONG_IP=$(minikube ip)
export KONG_PORT=$(kubectl get svc -n kong kong-kong-proxy -o jsonpath='{.spec.ports[?(@.port==80)].nodePort}')

echo "Kong Gateway URL: http://$KONG_IP:$KONG_PORT"

# 測試無認證訪問（應該失敗）
curl -i http://$KONG_IP:$KONG_PORT/simple-api/api/hello

# 測試有認證訪問（應該成功）
curl -i -H "apikey: my-secret-key" http://$KONG_IP:$KONG_PORT/simple-api/api/hello
```

**預期輸出結果**:

無認證訪問（401 錯誤）:
```
HTTP/1.1 401 Unauthorized
...
{"message":"No API key found in request"}
```

有認證訪問（200 成功）:
```
HTTP/1.1 200 OK
...
{
  "message": "Hello from Simple API!",
  "timestamp": "2025-10-25T08:00:00.000Z",
  "version": "1.0.0"
}
```

**注意事項和提示**:
- 確保使用正確的 API Key（與 consumer-secret.yaml 中定義的一致）
- 如果收到 404 錯誤，檢查 Ingress 配置和路徑
- 如果收到 503 錯誤，檢查 Simple API Pod 是否正常運行

**驗證方法**:
```bash
# 測試其他 API 端點
curl -H "apikey: my-super-secret-key" http://$KONG_IP:$KONG_PORT/simple-api/api/time
curl -H "apikey: my-super-secret-key" http://$KONG_IP:$KONG_PORT/simple-api/api/user/1

# 測試 POST 請求
curl -X POST \
  -H "apikey: my-super-secret-key" \
  -H "Content-Type: application/json" \
  -d '{"name":"測試","value":123}' \
  http://$KONG_IP:$KONG_PORT/simple-api/api/data
```

### 6.4 使用示範網頁測試

**目的**: 使用互動式網頁介面測試 Simple API 的所有端點。

**操作步驟**:

1. **在瀏覽器中打開示範網頁**:
```bash
# Linux/Mac
xdg-open demo-webpage.html  # Linux
open demo-webpage.html      # Mac

# Windows
start demo-webpage.html
```

2. **配置網頁設置**:
   - Kong Gateway URL: `http://<KONG_IP>:<KONG_PORT>`（使用上面獲取的值）
   - API Key: `my-secret-key`（或您創建的其他 key）

3. **測試各個端點**:
   - 點擊「GET /simple-api/api/hello」的測試按鈕
   - 點擊「GET /simple-api/api/time」的測試按鈕
   - 在用戶 ID 輸入框中輸入 `1`，測試「GET /simple-api/api/user/:id」
   - 編輯 JSON 數據，測試「POST /simple-api/api/data」

**預期結果**:
- 所有請求應該返回 200 OK 狀態碼
- 響應區域顯示完整的請求和響應信息
- JSON 數據應該有語法高亮顯示

**注意事項和提示**:
- 如果沒有輸入 API Key，所有請求應該返回 401 錯誤
- 網頁會顯示請求耗時，幫助評估性能
- 可以使用瀏覽器開發者工具（F12）查看網絡請求詳情

**驗證方法**:
```bash
# 檢查 Simple API 日誌，查看請求記錄
kubectl logs -n default -l app=simple-api --tail=50

# 檢查 Kong Gateway 日誌
kubectl logs -n kong -l app.kubernetes.io/name=kong --tail=50
```

### 6.5 Simple API 端點說明

**可用端點**:

| 端點 | 方法 | 描述 | 示例 |
|------|------|------|------|
| `/simple-api/api/hello` | GET | 返回歡迎訊息 | `curl -H "apikey: key" http://$KONG_IP:$KONG_PORT/simple-api/api/hello` |
| `/simple-api/api/time` | GET | 返回伺服器時間 | `curl -H "apikey: key" http://$KONG_IP:$KONG_PORT/simple-api/api/time` |
| `/simple-api/api/user/:id` | GET | 獲取用戶資訊（ID: 1,2,3） | `curl -H "apikey: key" http://$KONG_IP:$KONG_PORT/simple-api/api/user/1` |
| `/simple-api/api/data` | POST | 接收 JSON 數據 | `curl -X POST -H "apikey: key" -H "Content-Type: application/json" -d '{"test":1}' http://$KONG_IP:$KONG_PORT/simple-api/api/data` |
| `/health` | GET | 健康檢查（無需認證） | `curl http://$KONG_IP:$KONG_PORT/health` |

**詳細使用說明**:
請參考 [`API-Demo-Tutorial.md`](API-Demo-Tutorial.md) 獲取完整的 API 使用教學。

---

---

## 測試驗證階段

### 8.1 獲取 Kong Proxy IP

**目的**: 獲取 Kong Gateway 的外部訪問 IP。

**命令指令**:
```bash
# 獲取 Kong Gateway Proxy 的外部 IP
export PROXY_IP=$(kubectl get svc -n kong kong-gateway-proxy -o jsonpath='{.status.loadBalancer.ingress[0].ip}')
echo "Kong Proxy IP: $PROXY_IP"
```

**預期輸出結果**:
```
Kong Proxy IP: 192.168.1.100
```

**注意事項和提示**:
- LoadBalancer 類型的服務可能需要幾分鐘才能獲得外部 IP
- 如果使用本地 Kubernetes 集群，可能需要使用 NodePort 或其他方式訪問
- 保存此 IP 地址，後續測試會用到

**驗證方法**:
```bash
# 檢查服務詳細信息
kubectl describe svc -n kong kong-gateway-proxy
```

### 8.2 測試無認證訪問

**目的**: 驗證未經認證的請求被拒絕。

**命令指令**:
```bash
# 測試無認證訪問（應該失敗）
curl -i http://$PROXY_IP/nginx
```

**預期輸出結果**:
```
HTTP/1.1 401 Unauthorized
...
{"message":"No API key found in request"}
```

**注意事項和提示**:
- 401 錯誤表示 Key Authentication 插件正在工作
- 如果收到 503 錯誤，可能是後端服務或路由配置問題

**驗證方法**:
```bash
# 檢查 Kong 日誌
kubectl logs -n kong -l app.kubernetes.io/name=kong
```

### 8.3 測試有認證訪問

**目的**: 驗證使用正確 API 密鑰的請求被允許。

**命令指令**:
```bash
# 測試有認證訪問（應該成功）
curl -i http://$PROXY_IP/nginx -H "apikey: my-super-secret-key"
```

**預期輸出結果**:
```
HTTP/1.1 200 OK
...
<!DOCTYPE html>
<html>
<head>
    <title>Kong Backend Service - Nginx</title>
...
```

**注意事項和提示**:
- 200 響應表示認證成功且請求已轉發到後端服務
- 響應內容應該是我們自定義的 Nginx 頁面

**驗證方法**:
```bash
# 測試不同的路徑
curl -i http://$PROXY_IP/api -H "apikey: my-super-secret-key"
```

### 8.4 測試 Konga 管理界面

**目的**: 驗證 Konga 管理界面可以通過 Kong Gateway 正常訪問和配置。

**命令指令**:
```bash
# 獲取 Kong Gateway 的外部訪問地址
export KONG_IP=$(kubectl get nodes -o jsonpath='{.items[0].status.addresses[?(@.type=="InternalIP")].address}')
export KONG_PORT=$(kubectl get svc -n kong kong-kong-proxy -o jsonpath='{.spec.ports[?(@.port==80)].nodePort}')

# 方法 1: 通過 Kong Gateway 訪問 (推薦)
curl -H "Host: konga.local" http://$KONG_IP:$KONG_PORT/ -v

# 方法 2: 使用 port-forward 訪問 (臨時測試)
kubectl port-forward -n kong svc/konga 1337:1337 &
curl -i http://localhost:1337
```

**預期輸出結果**:
```
HTTP/1.1 302 Found
Content-Type: text/plain; charset=UTF-8
Content-Length: 31
Connection: keep-alive
X-Powered-By: Sails <sailsjs.org>
Location: /register
Vary: Accept
Date: Sat, 25 Oct 2025 05:56:49 GMT
Server: kong/3.9.1
X-Kong-Upstream-Latency: 39
X-Kong-Proxy-Latency: 4
Via: 1.1 kong/3.9.1
X-Kong-Request-Id: 7b8268587be7f7042c2000703a3c312b

Found. Redirecting to /register
```

**注意事項和提示**:
- 首次訪問時會自動重定向到 `/register` 頁面創建管理員帳戶
- 在 Konga 中創建連接時，使用 URL: `http://kong-gateway-admin.kong.svc.cluster.local:8001`
- 確保 PostgreSQL 資料庫已正確初始化
- 通過 Kong Gateway 訪問時，確保 Ingress 配置正確且 Kong Gateway 正在運行

**瀏覽器訪問方式**:
1. **通過 Kong Gateway (推薦)**:
   - 在本地 `/etc/hosts` 文件中添加: `$KONG_IP konga.local`
   - 然後在瀏覽器中訪問: `http://konga.local:$KONG_PORT`

2. **通過 port-forward (臨時)**:
   ```bash
   kubectl port-forward -n kong svc/konga 1337:1337
   # 然後在瀏覽器中訪問 http://localhost:1337
   ```

**驗證方法**:
```bash
# 檢查 Konga 日誌
kubectl logs -n kong -l app=konga --tail=50

# 檢查 Konga 與 Kong Admin API 的連接
kubectl exec -n kong -it $(kubectl get pod -n kong -l app=konga -o jsonpath='{.items[0].metadata.name}') -- \
  curl -s http://kong-gateway-admin.kong.svc.cluster.local:8001/status

# 檢查 Konga Ingress 狀態
kubectl get ingress -n kong konga-ingress
```

### 6.3 驗證 Kong 組件狀態

**目的**: 確認所有 Kong 組件正常運行。

**命令指令**:
```bash
# 檢查所有 Kong Pods
kubectl get pods -n kong

# 檢查所有 Kong Services
kubectl get svc -n kong

# 檢查 Kong Ingress 資源
kubectl get ingress -n kong
```

**預期輸出結果**:
```
NAME                                    READY   STATUS    RESTARTS   AGE
kong-gateway-xxxxx                      1/1     Running   0          10m
kong-gateway-xxxxx                      1/1     Running   0          10m
kong-ingress-controller-xxxxx           1/1     Running   0          10m
konga-xxxxx                             1/1     Running   0          5m
postgres-konga-xxxxx                    1/1     Running   0          5m
```

**驗證方法**:
```bash
# 檢查 Kong Gateway 健康狀態
kubectl exec -n kong -it $(kubectl get pod -n kong -l app.kubernetes.io/name=kong -o jsonpath='{.items[0].metadata.name}') -- \
  curl -s http://localhost:8001/status | jq
```

---

## 故障排除階段

### 7.1 常見問題和解決方案

#### 問題 1: Kong Pod 無法啟動

**症狀**:
```bash
kubectl get pods -n kong
# 顯示 Pod 處於 CrashLoopBackOff 或 Pending 狀態
```

**排查步驟**:
```bash
# 檢查 Pod 詳細信息
kubectl describe pod -n kong -l app.kubernetes.io/name=kong

# 檢查 Pod 日誌
kubectl logs -n kong -l app.kubernetes.io/name=kong

# 檢查資源限制
kubectl top nodes
kubectl top pods -n kong
```

**可能原因和解決方案**:
- 資源不足: 增加節點資源或調整 Kong 資源限制
- 配置錯誤: 檢查 values.yaml 文件語法
- 映像拉取失敗: 檢查網絡連接和映像倉庫訪問權限

#### 問題 2: LoadBalancer 獲取不到外部 IP

**症狀**:
```bash
kubectl get svc -n kong kong-gateway-proxy
# EXTERNAL-IP 欄位顯示 <pending>
```

**排查步驟**:
```bash
# 檢查服務詳細信息
kubectl describe svc -n kong kong-gateway-proxy

# 檢查雲端提供商配置
# (根據使用的雲端提供商執行相應命令)
```

**可能原因和解決方案**:
- 雲端提供商不支持 LoadBalancer: 使用 NodePort 或安裝 MetalLB
- 權限不足: 確保集群有創建 LoadBalancer 的權限
- 配置錯誤: 檢查雲端提供商的網絡配置

#### 問題 3: Konga 無法連接到 Kong Admin API

**症狀**:
- Konga UI 顯示連接錯誤
- 無法在 Konga 中查看 Kong 配置

**排查步驟**:
```bash
# 檢查 Konga 環境變量
kubectl exec -n kong -it $(kubectl get pod -n kong -l app=konga -o jsonpath='{.items[0].metadata.name}') -- env | grep KONG

# 測試從 Konga Pod 到 Kong Admin API 的連接
kubectl exec -n kong -it $(kubectl get pod -n kong -l app=konga -o jsonpath='{.items[0].metadata.name}') -- \
  curl http://kong-gateway-admin.kong.svc.cluster.local:8001

# 檢查 Konga 日誌
kubectl logs -n kong -l app=konga
```

**可能原因和解決方案**:
- Admin API URL 錯誤: 檢查 Konga 部署中的 KONG_ADMIN_URL
- 網絡連接問題: 檢查服務發現和網絡策略
- Admin API 未啟用: 檢查 Kong 配置中的 admin.enabled 設置

**具體修復步驟**:

**步驟 1: 識別正確的 Kong Admin API 端點**
```bash
# 列出所有 Kong 相關服務
kubectl get svc -n kong

# 在現代 Kong 部署中，Admin API 可能通過以下服務訪問：
# - kong-kong-manager (端口 8002) - Kong Manager UI 和 Admin API
# - kong-kong-proxy (端口 8001) - 傳統 Admin API 端口
```

**步驟 2: 更新 Konga 配置**
```bash
# 編輯 konga-deployment.yaml
# 將 KONG_ADMIN_URL 從:
# value: "http://kong-gateway-admin.kong.svc.cluster.local:8001"
# 更新為:
# value: "http://kong-kong-manager.kong.svc.cluster.local:8002"
```

**步驟 3: 重新部署 Konga**
```bash
# 應用修復後的配置
kubectl apply -f konga-deployment.yaml

# 等待 Pod 重新啟動
kubectl get pods -n kong -l app=konga -w

# 檢查新 Pod 的日誌
kubectl logs -n kong -l app=konga --tail=20
```

**步驟 4: 驗證修復**
```bash
# 測試 Konga GUI 訪問
curl -s http://192.168.49.2:30170/ | head -10

# 測試 API 端點
curl -s http://192.168.49.2:30170/api/settings
```

**驗證成功的標誌**:
- Konga 日誌顯示 "Kongnode seed planted" 而不是連接錯誤
- API 返回結構化 JSON 響應而不是連接錯誤
- Konga GUI 可以正常加載，沒有 "Error getting initial configuration" 消息

### 9.2 日誌收集和分析

**收集 Kong 日誌**:
```bash
# 收集所有 Kong 相關組件的日誌
kubectl logs -n kong -l app.kubernetes.io/name=kong --tail=100
kubectl logs -n kong -l app.kubernetes.io/name=kong-ingress-controller --tail=100
kubectl logs -n kong -l app=konga --tail=100

# 實時跟蹤日誌
kubectl logs -n kong -l app.kubernetes.io/name=kong -f
```

**收集系統事件**:
```bash
# 收集 Kong 相關事件
kubectl get events -n kong --sort-by='.lastTimestamp'

# 收集所有命名空間的事件
kubectl get events --all-namespaces --sort-by='.lastTimestamp'
```

**資源使用情況分析**:
```bash
# 檢查節點資源使用
kubectl top nodes

# 檢查 Pod 資源使用
kubectl top pods -n kong

# 檢查資源配額
kubectl describe quota
```

### 7.3 性能調優建議

**Kong Gateway 調優**:
```yaml
# 在 values.yaml 中調整資源限制
gateway:
  deployment:
    resources:
      limits:
        cpu: "2000m"  # 根據負載調整
        memory: "4Gi"  # 根據負載調整
      requests:
        cpu: "1000m"
        memory: "2Gi"
    replicas: 2  # 根據負載調整副本數
```

**監控和警報**:
- 考慮部署 Prometheus 和 Grafana 進行監控
- 設置關鍵指標的警報（響應時間、錯誤率等）
- 定期檢查日誌中的錯誤和警告

---

## 總結

本 SOP 提供了完整的 Kong API Gateway 部署流程，從環境準備到測試驗證。按照這些步驟，初學者可以成功部署一個功能完整的 Kong API Gateway，包括：

1. **DB-less 模式的 Kong Gateway** - 無需外部資料庫，簡化運維
2. **Konga 管理界面** - 提供友好的 Web GUI 進行管理
3. **安全認證** - 使用 API Key 保護 API 訪問
4. **負載平衡** - 多個後端服務副本提供高可用性
5. **靈活路由** - 支持基於主機和路徑的路由規則

### 後續步驟

部署完成後，您可以：

1. **添加更多後端服務** - 按照第 5 節的步驟部署其他服務
2. **配置更多插件** - 添加速率限制、CORS、JWT 等插件
3. **設置監控** - 部署監控解決方案來跟蹤性能
4. **配置 TLS** - 為 API 設置 HTTPS 加密
5. **設置高可用** - 配置多個 Kong 實例和故障轉移

---

## 8. 外部訪問配置階段

### 8.1 外部訪問概述

**目的**: 配置 Kong Gateway 以支持從外部網絡訪問。

**適用場景**:
- 從另一台電腦訪問 Kong 管理界面
- 從外部客戶端調用 API 服務
- 測試和驗證外部連接性

### 8.2 當前外部訪問配置

**網絡信息**:
```bash
# 獲取 Minikube IP
minikube ip
# 輸出: 192.168.49.2

# 查看服務端口
kubectl get svc -n kong kong-gateway-proxy
# Kong Proxy: 80:30170/TCP, 443:31914/TCP
```

**訪問端點**:
- **Konga 管理界面**: http://192.168.49.2:30170/
- **Konga API**: http://192.168.49.2:30170/api/settings
- **HTTPS 訪問**: https://192.168.49.2:31914/

### 8.3 外部訪問測試

**測試 Konga 訪問**:
```bash
# 測試 Konga 管理界面
curl -s -o /dev/null -w "HTTP Status: %{http_code}\n" http://192.168.49.2:30170/
# 預期: HTTP Status: 200

# 測試 Konga API
curl -s -o /dev/null -w "HTTP Status: %{http_code}\n" http://192.168.49.2:30170/api/settings
# 預期: HTTP Status: 200

# 瀏覽器訪問
# 打開瀏覽器訪問: http://192.168.49.2:30170/
```

### 8.4 網絡配置

**從同一網絡訪問**:
- 確保客戶端可以路由到 192.168.49.2
- 檢查防火牆設置，允許端口 30170 和 31914

**從不同網絡訪問**:
```bash
# 在 Minikube 主機上設置端口轉發
sudo iptables -t nat -A PREROUTING -p tcp --dport 8080 -j DNAT --to-destination 192.168.49.2:30170
sudo iptables -t nat -A POSTROUTING -p tcp -d 192.168.49.2 --dport 30170 -j MASQUERADE

# 開放防火牆端口
sudo ufw allow 8080/tcp
```

### 8.5 安全配置建議

**生產環境安全措施**:
1. **使用 HTTPS**: 始終使用 HTTPS 端口 (31914) 訪問
2. **配置真實域名**: 在 Ingress 中配置真實域名而非 IP
3. **網絡隔離**: 使用 NetworkPolicy 限制訪問來源
4. **API Key 管理**: 定期輪換 API Key，使用強密碼
5. **監控和日誌**: 監控訪問日誌，設置警報

**SSL/TLS 配置示例**:
```yaml
# 在 Ingress 中配置 TLS
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: konga-ingress
  namespace: kong
  annotations:
    kubernetes.io/ingress.class: "kong"
    konghq.com/strip-path: "true"
spec:
  tls:
  - hosts:
    - your-domain.com
    secretName: your-tls-secret
  rules:
  - host: your-domain.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: konga
            port:
              number: 1337
```

### 8.6 故障排除

**常見問題和解決方案**:

1. **連接超時**:
   ```bash
   # 檢查 Minikube 狀態
   minikube status
   
   # 檢查服務狀態
   kubectl get svc -n kong
   
   # 重啟 Minikube (如果需要)
   minikube stop && minikube start
   ```

2. **404 Not Found**:
   ```bash
   # 檢查 Ingress 配置
   kubectl get ingress -n kong -o yaml
   
   # 檢查路由規則
   kubectl describe ingress konga-ingress -n kong
   ```

3. **Konga 界面無法載入**:
   ```bash
   # 檢查 Konga Pod 狀態
   kubectl get pods -n kong -l app=konga
   
   # 檢查 Konga 日誌
   kubectl logs -n kong -l app=konga --tail=50
   
   # 檢查 Konga Ingress
   kubectl describe ingress -n kong konga-ingress
   ```

### 8.7 性能優化

**網絡性能優化**:
1. **調整資源限制**: 根據負載調整 CPU 和記憶體限制
2. **配置緩存**: 啟用 Kong 的緩存功能
3. **連接池**: 配置適當的連接池大小
4. **監控指標**: 設置 Prometheus 監控

**資源配置示例**:
```yaml
# 在 values.yaml 中調整資源
gateway:
  deployment:
    resources:
      limits:
        cpu: "2000m"
        memory: "4Gi"
      requests:
        cpu: "1000m"
        memory: "2Gi"
    replicas: 3  # 高可用配置
```

### 8.8 外部訪問檢查清單

**部署前檢查**:
- [ ] Minikube 運行正常
- [ ] 所有 Kong Pod 處於 Running 狀態
- [ ] 服務端口正確配置
- [ ] Ingress 規則正確設置
- [ ] 防火牆規則允許外部訪問

**功能測試**:
- [ ] Konga 管理界面可訪問
- [ ] Konga API 端點正常響應
- [ ] HTTPS 訪問正常 (如果配置)
- [ ] 從不同客戶端訪問成功

**安全檢查**:
- [ ] 敏感信息未暴露
- [ ] 訪問日誌正常記錄
- [ ] 網絡隔離配置有效

---

## 9. 總結

### 參考資源

- [Kong 官方文檔](https://docs.konghq.com/)
- [Kong Ingress Controller 文檔](https://docs.konghq.com/kubernetes-ingress-controller/)
- [Konga GitHub 倉庫](https://github.com/pantsel/konga)
- [Kubernetes 官方文檔](https://kubernetes.io/docs/)

如有問題，請參考第 9 節的故障排除指南或查閱相關官方文檔。