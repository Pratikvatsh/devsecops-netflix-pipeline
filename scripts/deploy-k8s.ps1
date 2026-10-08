Write-Host "Applying Kubernetes manifests..."
kubectl apply -f Kubernetes/deployment.yml
kubectl apply -f Kubernetes/service.yml

Write-Host "Checking resources..."
kubectl get deployments
kubectl get pods
kubectl get services
