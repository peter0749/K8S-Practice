# Kong API Gateway Kubernetes Deployment

[![GitHub stars](https://img.shields.io/github/stars/username/kong-k8s-deployment.svg)](https://github.com/username/kong-k8s-deployment)
[![GitHub forks](https://img.shields.io/github/forks/username/kong-k8s-deployment.svg)](https://github.com/username/kong-k8s-deployment)
[![GitHub issues](https://img.shields.io/github/issues/username/kong-k8s-deployment.svg)](https://github.com/username/kong-k8s-deployment/issues)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)

## 🚀 專案概述

這是一個完整的 Kong API Gateway 在 Kubernetes 上的部署實戰專案，包含：

- Kong Gateway (DB-less 模式)
- Konga GUI 管理工具
- PostgreSQL 資料庫
- 示範 API 服務
- 完整的安全配置
- 詳細的技術文檔

## 📖 技術部落格

閱讀完整的技术實戰文章：[blog-article.html](blog-article.html)

## 🏗️ 系統架構

```mermaid
graph TB
    A[用戶] --> B[Kong Gateway]
    B --> C[Simple API Service]
    B --> D[Konga GUI]
    D --> E[PostgreSQL]
```

## 🚀 快速開始

### 前置要求
- Kubernetes 集群 (Minikube 推薦)
- kubectl 和 helm 工具

### 一鍵部署
```bash
# 克隆專案
git clone https://github.com/username/kong-k8s-deployment.git
cd kong-k8s-deployment

# 執行部署腳本
./deploy.sh
```

### 手動部署

#### 1️⃣ 部署 Kong Gateway
```bash
# 創建命名空間
kubectl create namespace kong

# 添加 Kong Helm Repository
helm repo add kong https://charts.konghq.com
helm repo update

# 安裝 Kong Gateway
helm install kong kong/kong --namespace kong --values values.yaml
```

#### 2️⃣ 部署管理工具和資料庫
```bash
# 部署 PostgreSQL (Konga 專用)
kubectl apply -f postgres-deployment.yaml

# 部署 Konga 管理界面
kubectl apply -f konga-deployment.yaml
kubectl apply -f konga-ingress.yaml
```

#### 3️⃣ 部署示範 API
```bash
# 部署 Simple API 服務
kubectl apply -f simple-api-deployment.yaml
kubectl apply -f simple-api-ingress.yaml

# 創建 API Consumer 和 Key
kubectl apply -f consumer-secret.yaml
kubectl apply -f consumer.yaml
```

#### 4️⃣ 驗證部署
```bash
# 檢查所有 Pod 狀態
kubectl get pods -n kong
kubectl get pods -n default -l app=simple-api

# 獲取訪問信息
export KONG_IP=$(minikube ip)
export KONG_PORT=$(kubectl get svc -n kong kong-kong-proxy -o jsonpath='{.spec.ports[?(@.port==80)].nodePort}')

echo "🎉 Kong Gateway URL: http://$KONG_IP:$KONG_PORT"
echo "🎨 Konga 管理界面: http://$KONG_IP:$KONG_PORT/"
```

## 📚 文檔結構

- [完整技術文檔](Kong-API-Gateway-Documentation.md)
- [部署標準作業程序](Kong-Deployment-SOP.md)
- [系統配置摘要](System-Configuration-Summary.md)
- [外部訪問指南](External-Access-Guide.md)
- [API 示範教程](API-Demo-Tutorial.md)
- [快速參考手冊](Quick-Reference-Card.md)

## 🎯 功能特性

- ✅ Kong API Gateway (v3.9.1)
- ✅ Konga GUI 管理界面
- ✅ API Key 認證
- ✅ Ingress 路由配置
- ✅ 完整的監控和日誌
- ✅ 詳細的故障排除指南

## 📊 系統狀態

| 組件 | 狀態 | 版本 |
|------|------|------|
| Kong Gateway | ✅ 運行中 | v3.9.1 |
| Konga | ✅ 運行中 | v0.14.9 |
| PostgreSQL | ✅ 運行中 | latest |
| Simple API | ✅ 運行中 | v1.0.0 |

## 🌐 訪問端點

| 服務 | URL | 說明 |
|------|-----|------|
| **Konga 管理界面** | `http://192.168.49.2:30170/` | Web GUI 管理 Kong |
| **Simple API** | `http://192.168.49.2:30170/simple-api/api/*` | 示範 API 端點 |
| **Kong Proxy** | `http://192.168.49.2:30170` | API Gateway 入口 |

> **注意**：實際 IP 和端口可能不同，請使用以下命令獲取：
> ```bash
> export KONG_IP=$(minikube ip)
> export KONG_PORT=$(kubectl get svc -n kong kong-gateway-proxy -o jsonpath='{.spec.ports[?(@.port==80)].nodePort}')
> echo "Kong URL: http://$KONG_IP:$KONG_PORT"
> ```

## 🧪 測試 API

### 使用互動式網頁測試
```bash
# 在瀏覽器中打開測試網頁
xdg-open demo-webpage.html  # Linux
open demo-webpage.html      # Mac
start demo-webpage.html     # Windows
```

### 使用命令行測試
```bash
# 測試示範 API（使用 API Key）
curl -H "apikey: my-super-secret-key" http://$KONG_IP:$KONG_PORT/simple-api/api/hello

# 預期響應
# {
#   "message": "Hello from Simple API!",
#   "timestamp": "2025-10-25T08:00:00.000Z",
#   "version": "1.0.0"
# }
```

### 可用的 API 端點

| 端點 | 方法 | 描述 | 示例 |
|------|------|------|------|
| `/simple-api/api/hello` | GET | 返回歡迎訊息 | `curl -H "apikey: my-super-secret-key" http://$KONG_IP:$KONG_PORT/simple-api/api/hello` |
| `/simple-api/api/time` | GET | 返回伺服器時間 | `curl -H "apikey: my-super-secret-key" http://$KONG_IP:$KONG_PORT/simple-api/api/time` |
| `/simple-api/api/user/:id` | GET | 獲取用戶資訊 | `curl -H "apikey: my-super-secret-key" http://$KONG_IP:$KONG_PORT/simple-api/api/user/1` |
| `/simple-api/api/data` | POST | 接收 JSON 數據 | `curl -X POST -H "apikey: my-super-secret-key" -H "Content-Type: application/json" -d '{"test":1}' http://$KONG_IP:$KONG_PORT/simple-api/api/data` |

## 🔧 常見任務

### 檢查系統狀態
```bash
# 檢查所有 Kong 組件
kubectl get pods -n kong
kubectl get svc -n kong

# 檢查 Simple API
kubectl get pods -n default -l app=simple-api
kubectl get ingress -n default
```

### 查看日誌
```bash
# Kong Gateway 日誌
kubectl logs -n kong -l app.kubernetes.io/name=kong --tail=50

# Simple API 日誌
kubectl logs -n default -l app=simple-api --tail=50

# Konga 日誌
kubectl logs -n kong -l app=konga --tail=50
```

### 重啟服務
```bash
# 重啟 Kong Gateway
kubectl rollout restart deployment -n kong -l app.kubernetes.io/name=kong

# 重啟 Simple API
kubectl rollout restart deployment -n default simple-api

# 重啟 Konga
kubectl rollout restart deployment -n kong konga
```

### 清理部署
```bash
# 刪除 Simple API
kubectl delete -f simple-api-ingress.yaml
kubectl delete -f simple-api-deployment.yaml

# 刪除 Konga
kubectl delete -f konga-ingress.yaml
kubectl delete -f konga-deployment.yaml
kubectl delete -f postgres-deployment.yaml

# 卸載 Kong
helm uninstall kong -n kong

# 刪除命名空間
kubectl delete namespace kong
```

## ❓ 故障排除

### 無法訪問 Kong Gateway
```bash
# 檢查 Minikube 狀態
minikube status

# 檢查 Kong 服務
kubectl get svc -n kong kong-gateway-proxy

# 重新獲取訪問信息
export KONG_IP=$(minikube ip)
export KONG_PORT=$(kubectl get svc -n kong kong-gateway-proxy -o jsonpath='{.spec.ports[?(@.port==80)].nodePort}')
```

### API 返回 401 錯誤
```bash
# 檢查 API Key
kubectl get secret -n default -l konghq.com/credential=key-auth

# 查看 Secret 內容
kubectl get secret test-user-key -n default -o jsonpath='{.data.key}' | base64 -d
```

### Pod 無法啟動
```bash
# 查看 Pod 狀態
kubectl describe pod -n kong <pod-name>

# 查看 Pod 日誌
kubectl logs -n kong <pod-name>
```

## 🚀 擴展功能

### 添加您的後端服務
1. 部署您的微服務
2. 創建 Ingress 規則
3. 應用認證和限流插件

### 配置更多插件
- Rate Limiting（速率限制）
- CORS（跨域資源共享）
- JWT Authentication（JWT 認證）
- Request Transformer（請求轉換）

### 啟用監控
- 部署 Prometheus 和 Grafana
- 配置 Kong 指標收集
- 設置告警規則

### 生產環境準備
- 配置 HTTPS/TLS
- 設置網絡策略
- 實施備份策略
- 配置高可用性

## 📚 學習資源

- 閱讀 [`Kong-API-Gateway-Documentation.md`](Kong-API-Gateway-Documentation.md) 了解高級配置
- 查看 [`API-Demo-Tutorial.md`](API-Demo-Tutorial.md) 學習如何添加新的 API 端點
- 參考官方文檔探索更多 Kong 插件

### 官方資源
- [Kong 官方文檔](https://docs.konghq.com/)
- [Kong Ingress Controller](https://docs.konghq.com/kubernetes-ingress-controller/)
- [Konga GitHub](https://github.com/pantsel/konga)
- [Kubernetes 文檔](https://kubernetes.io/docs/)

## 🤝 貢獻指南

歡迎提交 Issue 和 Pull Request！

### 開發流程
1. Fork 專案
2. 創建功能分支 (`git checkout -b feature/AmazingFeature`)
3. 提交更改 (`git commit -m 'Add some AmazingFeature'`)
4. 推送到分支 (`git push origin feature/AmazingFeature`)
5. 開啟 Pull Request

## 📄 許可證

MIT License - 詳見 [LICENSE](LICENSE) 文件

## 🙏 致謝

- [Kong](https://konghq.com/) - 強大的 API Gateway
- [Konga](https://github.com/pantsel/konga) - 友好的管理界面
- [Kubernetes](https://kubernetes.io/) - 容器編排平台
- [Helm](https://helm.sh/) - Kubernetes 包管理器

---

**🎉 祝您使用愉快！**

如有任何問題，請參考相關文檔或提交 Issue。