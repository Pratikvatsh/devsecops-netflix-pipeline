#!/usr/bin/env bash
set -e

echo "Applying Kubernetes manifests from Kubernetes/ directory..."
kubectl apply -f Kubernetes/deployment.yml
kubectl apply -f Kubernetes/service.yml

echo "Checking deployment and pods status..."
kubectl get deployments
kubectl get pods
kubectl get services
