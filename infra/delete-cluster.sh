#!/usr/bin/env bash
# Delete everything created for the project (run in AWS CloudShell).
set -euo pipefail

# 1. Stop ArgoCD from recreating resources
kubectl delete application restaurant -n argocd --ignore-not-found
# 2. Delete the app: this also removes its AWS Load Balancer
kubectl delete namespace restaurant --ignore-not-found
# Grafana also has its own Load Balancer
kubectl delete namespace monitoring --ignore-not-found
sleep 60
# 3. Delete the cluster, node group and VPC
eksctl delete cluster --name restaurant --region us-east-1 --wait
# 4. Check that nothing is left
aws eks list-clusters --region us-east-1
