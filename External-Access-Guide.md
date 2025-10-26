# Kong Gateway 外部訪問指南

## 概述

本指南說明如何從另一台電腦訪問部署在 Minikube 中的 Kong Gateway，無需使用 Host header hack。

## 當前配置狀態

### 網絡配置
- **Minikube IP**: 192.168.49.2
- **Kong Proxy NodePort**: 30170 (HTTP) / 31914 (HTTPS)
- **Kong Manager NodePort**: 32230 (HTTP) / 32027 (HTTPS)

### 服務端點
- **Konga 管理界面**: http://192.168.49.2:30170/
- **Konga API**: http://192.168.49.2:30170/api/settings (無需認證)

## 外部訪問方法

### 1. 直接 IP 訪問 (推薦)

從任何網絡中的電腦，直接使用以下 URL 訪問：

#### 訪問 Konga 管理界面
```bash
# 瀏覽器訪問
http://192.168.49.2:30170/

# 或使用 curl 測試
curl http://192.168.49.2:30170/
```

#### 訪問 Konga API
```bash
# 測試 Konga API 端點
curl http://192.168.49.2:30170/api/settings

# 返回 Konga 設定信息
```

### 2. 網絡配置要求

#### 從同一網絡訪問
確保客戶端電腦與 Minikube 主機在同一網絡中，或可以路由到 192.168.49.2。

#### 從不同網絡訪問
如果需要從不同網絡訪問，需要：

1. **端口轉發配置** (在 Minikube 主機上)：
```bash
# 將外部端口轉發到 Minikube
sudo iptables -t nat -A PREROUTING -p tcp --dport 8080 -j DNAT --to-destination 192.168.49.2:30170
sudo iptables -t nat -A POSTROUTING -p tcp -d 192.168.49.2 --dport 30170 -j MASQUERADE
```

2. **防火牆配置**：
```bash
# 在 Minikube 主機上開放端口
sudo ufw allow 8080/tcp
# 或使用 iptables
sudo iptables -A INPUT -p tcp --dport 8080 -j ACCEPT
```

### 3. 安全考量

#### 生產環境建議
1. **使用 HTTPS**：
```bash
# 使用 HTTPS 端口
https://192.168.49.2:31914/
```

2. **配置真實域名**：
```yaml
# 在 Ingress 配置中添加真實域名
spec:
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

3. **網絡隔離**：
- 使用 NetworkPolicy 限制訪問
- 配置防火牆規則
- 使用 VPN 或專用網絡

## 已解決的問題

### 已解決的問題

#### 問題 1: Konga "Error getting initial configuration" 錯誤

#### 問題描述
用戶通過 SSH tunnel 訪問 http://192.168.49.2:30170/ 時，Konga 界面顯示 "Error getting initial configuration" 錯誤。

#### 根本原因
在 [`nginx-ingress.yaml.bak`](nginx-ingress.yaml.bak:30) 中存在路由衝突：
- 第 30 行配置了 `/api` 路徑指向 `nginx-service`
- 這導致 Konga 的 API 請求（如 `/api/settings`）被錯誤地路由到 nginx-service
- nginx-service 沒有 `/api/settings` 端點，因此返回 404 錯誤
- Konga 前端無法獲取初始配置，顯示錯誤信息

#### 診斷過程
1. **測試 API 端點**：
   ```bash
   curl -v http://192.168.49.2:30170/api/settings
   # 返回: HTTP/1.1 404 Not Found (來自 nginx)
   ```

2. **直接訪問 Konga 服務**：
   ```bash
   kubectl run curl-test --image=curlimages/curl:latest --rm -it --restart=Never -n kong \
     -- curl -v http://konga.kong.svc.cluster.local:1337/api/settings
   # 返回: HTTP/1.1 200 OK (正常工作)
   ```

3. **發現路由衝突**：
   - 檢查 Ingress 配置發現 nginx-ingress 捕獲了 `/api` 路徑
   - 這與 Konga 的 API 端點產生衝突

#### 解決方案
確保 Konga Ingress 配置正確，不要有路徑衝突：

```yaml
# konga-ingress.yaml 正確配置
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: konga-ingress
  namespace: kong
  annotations:
    kubernetes.io/ingress.class: "kong"
spec:
  rules:
  - http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: konga
            port:
              number: 1337
```

#### 驗證修復
```bash
# 應用修復
kubectl apply -f nginx-ingress.yaml

# 測試 API 端點
curl -v http://192.168.49.2:30170/api/settings
# 返回: HTTP/1.1 200 OK (已修復)

# 測試根路徑
curl -s -o /dev/null -w "HTTP Status: %{http_code}\n" http://192.168.49.2:30170/
# 返回: HTTP Status: 200 (正常)
```

#### 經驗教訓
1. **路由優先級**: Kong Ingress Controller 按照 Ingress 資源的創建順序和路徑匹配規則處理請求
2. **路徑衝突檢測**: 在添加新的 Ingress 規則時，需要檢查是否與現有路由衝突
3. **調試策略**:
   - 先測試服務本身是否正常（直接訪問 Service）
   - 再測試通過 Ingress 的訪問
   - 比較兩者差異找出問題所在
4. **路徑設計**: 為不同服務使用不同的路徑前綴，避免衝突

#### 問題 2: 如何添加自己的後端服務

如果您需要通過 Kong 路由自己的後端服務，請按照以下步驟：

1. **部署您的服務**:
```bash
kubectl apply -f your-service-deployment.yaml
```

2. **創建 Ingress 規則**:
```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: your-service-ingress
  namespace: default
  annotations:
    kubernetes.io/ingress.class: kong
    konghq.com/strip-path: "true"
    # 可選：添加插件保護您的服務
    # konghq.com/plugins: key-auth-plugin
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

3. **測試訪問**:
```bash
curl http://$(minikube ip):30170/your-service
```

## 故障排除

### 常見問題

#### 1. 連接超時
**症狀**: `curl: (7) Failed to connect to 192.168.49.2 port 30170: Connection timed out`

**解決方案**:
```bash
# 檢查 Minikube 狀態
minikube status

# 檢查服務狀態
kubectl get svc -n kong

# 檢查 Pod 狀態
kubectl get pods -n kong

# 重啟 Minikube (如果需要)
minikube stop && minikube start
```

#### 2. 404 Not Found
**症狀**: 訪問錯誤路徑返回 404

**解決方案**:
```bash
# 檢查 Ingress 配置
kubectl get ingress -n kong -o yaml

# 檢查路由規則
kubectl describe ingress konga-ingress -n kong
```

#### 3. 401 Unauthorized
**症狀**: API 訪問返回 401 錯誤

**解決方案**:
```bash
# 檢查 API Key
kubectl get secret my-user-key -n default -o yaml

# 解碼 API Key
echo "bXktc3VwZXItc2VjcmV0LWtleQ==" | base64 -d

# 檢查 Consumer 配置
kubectl get kongconsumer -n default
```

#### 4. 503 Service Unavailable
**症狀**: 後端服務不可用

**解決方案**:
```bash
# 檢查後端服務
kubectl get svc -n default

# 檢查後端 Pod
kubectl get pods -n default

# 檢查 Kong 日誌
kubectl logs -n kong -l app.kubernetes.io/name=kong
```

### 調試命令

#### 網絡連接測試
```bash
# 測試端口連通性
telnet 192.168.49.2 30170

# 使用 nmap 掃描端口
nmap -p 30170 192.168.49.2

# 檢查路由
traceroute 192.168.49.2
```

#### 服務狀態檢查
```bash
# 檢查所有服務
kubectl get svc -A

# 檢查 Ingress 狀態
kubectl get ingress -A

# 檢查事件
kubectl get events -n kong --sort-by=.metadata.creationTimestamp
```

## 配置文件摘要

### 修改的文件

#### 1. konga-ingress.yaml
- 移除了 `host: konga.local` 依賴
- 移除了 `konghq.com/plugins: key-auth` 註釋
- 配置為接受基於 IP 的訪問

#### 2. values.yaml
- 將 `gateway.proxy.type` 從 `LoadBalancer` 改為 `NodePort`
- 添加了 `httpNodePort: 30080` 和 `tlsNodePort: 30443` 配置

### 當前服務配置
```yaml
# Kong Proxy 服務
NAME                TYPE           CLUSTER-IP       EXTERNAL-IP   PORT(S)                         AGE
kong-kong-proxy     LoadBalancer   10.104.171.153   <pending>     80:30170/TCP,443:31914/TCP      54s

# Konga 服務
NAME    TYPE        CLUSTER-IP      EXTERNAL-IP   PORT(S)    AGE
konga   ClusterIP   10.110.8.134   <none>        1337/TCP   76m
```

## 後續步驟

### 1. 生產環境部署
1. 配置真實域名和 SSL 證書
2. 設置負載均衡器 (如 MetalLB 或雲端 LB)
3. 配置網絡安全組和防火牆
4. 實施監控和日誌收集

### 2. 高可用配置
1. 增加 Kong Gateway 副本數
2. 配置資料庫集群 (如果使用 DB 模式)
3. 設置健康檢查和自動恢復
4. 配置災難恢復

### 3. 性能優化
1. 調整資源限制和請求
2. 配置緩存策略
3. 優化插件配置
4. 實施速率限制

## 聯絡信息

如有問題或需要協助，請參考：
- Kong 官方文檔: https://docs.konghq.com/
- Kubernetes 文檔: https://kubernetes.io/docs/
- Minikube 文檔: https://minikube.sigs.k8s.io/docs/