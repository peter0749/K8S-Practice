#!/bin/bash

# Kong API Gateway Kubernetes Deployment Script
# Author: Peter Chen
# Version: 1.0.0

set -e  # Exit on any error

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Function to print colored output
print_status() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Function to check if command exists
command_exists() {
    command -v "$1" >/dev/null 2>&1
}

# Function to wait for pod to be ready
wait_for_pod() {
    local namespace=$1
    local label=$2
    local timeout=${3:-300}
    
    print_status "Waiting for pod with label '$label' in namespace '$namespace' to be ready..."
    
    local elapsed=0
    while [ $elapsed -lt $timeout ]; do
        local ready=$(kubectl get pods -n "$namespace" -l "$label" -o jsonpath='{.items[?(@.status.phase=="Running")].status.containerStatuses[?(@.ready==true)].name}' | wc -w)
        local total=$(kubectl get pods -n "$namespace" -l "$label" --no-headers | wc -l)
        
        if [ "$ready" -eq "$total" ] && [ "$total" -gt 0 ]; then
            print_success "All $total pod(s) are ready"
            return 0
        fi
        
        sleep 5
        elapsed=$((elapsed + 5))
        echo -n "."
    done
    
    echo
    print_error "Timeout waiting for pods to be ready"
    return 1
}

# Function to check deployment status
check_deployment() {
    local namespace=$1
    local deployment=$2
    
    print_status "Checking deployment status for $deployment..."
    
    local status=$(kubectl get deployment -n "$namespace" "$deployment" -o jsonpath='{.status.readyReplicas}/{.status.replicas}' 2>/dev/null || echo "0/0")
    
    if [[ "$status" == "0/0" ]]; then
        print_error "Deployment $deployment not found"
        return 1
    fi
    
    local ready=$(echo "$status" | cut -d'/' -f1)
    local total=$(echo "$status" | cut -d'/' -f2)
    
    if [ "$ready" -eq "$total" ] && [ "$total" -gt 0 ]; then
        print_success "Deployment $deployment is ready ($ready/$total replicas)"
        return 0
    else
        print_warning "Deployment $deployment is not ready ($ready/$total replicas)"
        return 1
    fi
}

# Main deployment function
main() {
    print_status "🚀 Starting Kong API Gateway deployment to Kubernetes..."
    
    # Check prerequisites
    print_status "Checking prerequisites..."
    
    if ! command_exists kubectl; then
        print_error "kubectl is not installed. Please install kubectl first."
        exit 1
    fi
    
    if ! command_exists helm; then
        print_error "helm is not installed. Please install helm first."
        exit 1
    fi
    
    # Check Kubernetes connection
    if ! kubectl cluster-info >/dev/null 2>&1; then
        print_error "Cannot connect to Kubernetes cluster. Please check your kubeconfig."
        exit 1
    fi
    
    print_success "Prerequisites check passed"
    
    # Create namespace
    print_status "Creating Kong namespace..."
    kubectl create namespace kong --dry-run=client -o yaml | kubectl apply -f -
    print_success "Kong namespace created/verified"
    
    # Add Kong Helm repository
    print_status "Adding Kong Helm repository..."
    helm repo add kong https://charts.konghq.com
    helm repo update
    print_success "Kong Helm repository added"
    
    # Deploy Kong Gateway
    print_status "Deploying Kong Gateway..."
    if [ -f "values.yaml" ]; then
        helm upgrade --install kong kong/kong --namespace kong -f values.yaml
    else
        print_warning "values.yaml not found, using default configuration"
        helm upgrade --install kong kong/kong --namespace kong
    fi
    print_success "Kong Gateway deployed"
    
    # Wait for Kong Gateway to be ready
    wait_for_pod "kong" "app.kubernetes.io/name=kong" 300
    
    # Deploy PostgreSQL
    print_status "Deploying PostgreSQL for Konga..."
    if [ -f "postgres-deployment.yaml" ]; then
        kubectl apply -f postgres-deployment.yaml
        print_success "PostgreSQL deployed"
        
        # Wait for PostgreSQL to be ready
        wait_for_pod "kong" "app=postgres" 180
    else
        print_warning "postgres-deployment.yaml not found, skipping PostgreSQL deployment"
    fi
    
    # Deploy Konga
    print_status "Deploying Konga management interface..."
    if [ -f "konga-deployment.yaml" ]; then
        kubectl apply -f konga-deployment.yaml
        print_success "Konga deployed"
        
        # Wait for Konga to be ready
        wait_for_pod "kong" "app=konga" 180
    else
        print_warning "konga-deployment.yaml not found, skipping Konga deployment"
    fi
    
    # Deploy Konga Ingress
    if [ -f "konga-ingress.yaml" ]; then
        kubectl apply -f konga-ingress.yaml
        print_success "Konga Ingress configured"
    else
        print_warning "konga-ingress.yaml not found, skipping Konga Ingress configuration"
    fi
    
    # Deploy Simple API
    print_status "Deploying Simple API service..."
    if [ -f "simple-api-deployment.yaml" ]; then
        kubectl apply -f simple-api-deployment.yaml
        print_success "Simple API deployed"
        
        # Wait for Simple API to be ready
        wait_for_pod "default" "app=simple-api" 180
    else
        print_warning "simple-api-deployment.yaml not found, skipping Simple API deployment"
    fi
    
    # Deploy Simple API Ingress
    if [ -f "simple-api-ingress.yaml" ]; then
        kubectl apply -f simple-api-ingress.yaml
        print_success "Simple API Ingress configured"
    else
        print_warning "simple-api-ingress.yaml not found, skipping Simple API Ingress configuration"
    fi
    
    # Deploy authentication components
    print_status "Deploying authentication components..."
    
    if [ -f "key-auth-plugin.yaml" ]; then
        kubectl apply -f key-auth-plugin.yaml
        print_success "Key authentication plugin deployed"
    else
        print_warning "key-auth-plugin.yaml not found, skipping plugin deployment"
    fi
    
    if [ -f "consumer-secret.yaml" ]; then
        kubectl apply -f consumer-secret.yaml
        print_success "Consumer secret deployed"
    else
        print_warning "consumer-secret.yaml not found, skipping consumer secret deployment"
    fi
    
    if [ -f "consumer.yaml" ]; then
        kubectl apply -f consumer.yaml
        print_success "Consumer deployed"
    else
        print_warning "consumer.yaml not found, skipping consumer deployment"
    fi
    
    # Get access information
    print_status "Getting access information..."
    
    # Try to get Minikube IP first, then fallback to other methods
    if command_exists minikube && minikube status >/dev/null 2>&1; then
        KONG_IP=$(minikube ip)
    else
        # Try to get external IP from Kong service
        KONG_IP=$(kubectl get svc -n kong kong-kong-proxy -o jsonpath='{.status.loadBalancer.ingress[0].ip}' 2>/dev/null || echo "")
        
        if [ -z "$KONG_IP" ]; then
            # Fallback to NodePort
            KONG_IP="localhost"
        fi
    fi
    
    # Get port
    KONG_HTTP_PORT=$(kubectl get svc -n kong kong-kong-proxy -o jsonpath='{.spec.ports[?(@.port==80)].nodePort}' 2>/dev/null || echo "80")
    KONG_HTTPS_PORT=$(kubectl get svc -n kong kong-kong-proxy -o jsonpath='{.spec.ports[?(@.port==443)].nodePort}' 2>/dev/null || echo "443")
    
    # Display deployment summary
    echo
    print_success "🎉 Deployment completed successfully!"
    echo
    echo "=== 📊 Deployment Summary ==="
    echo
    echo "🌐 Access URLs:"
    echo "  Kong Gateway (HTTP):  http://$KONG_IP:$KONG_HTTP_PORT"
    echo "  Kong Gateway (HTTPS): https://$KONG_IP:$KONG_HTTPS_PORT"
    echo "  Konga Management:     http://$KONG_IP:$KONG_HTTP_PORT/"
    echo "  Simple API:           http://$KONG_IP:$KONG_HTTP_PORT/simple-api/api/*"
    echo
    echo "🔑 API Testing:"
    echo "  curl -H \"apikey: my-super-secret-key\" http://$KONG_IP:$KONG_HTTP_PORT/simple-api/api/hello"
    echo
    echo "📋 Useful Commands:"
    echo "  Check pods:           kubectl get pods -n kong"
    echo "  Check services:       kubectl get svc -n kong"
    echo "  Check ingress:        kubectl get ingress -A"
    echo "  View Kong logs:       kubectl logs -n kong -l app.kubernetes.io/name=kong --tail=50"
    echo "  View Konga logs:      kubectl logs -n kong -l app=konga --tail=50"
    echo
    echo "📚 Documentation:"
    echo "  Read the blog article: blog-article.html"
    echo "  View full docs:       Kong-API-Gateway-Documentation.md"
    echo "  Quick reference:      Quick-Reference-Card.md"
    echo
    
    # Verify deployments
    echo "=== 🔍 Deployment Verification ==="
    echo
    
    check_deployment "kong" "kong-kong"
    check_deployment "kong" "konga"
    check_deployment "default" "simple-api"
    
    echo
    print_success "✅ All done! Your Kong API Gateway is ready to use."
}

# Script execution
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi