#!/usr/bin/env bash
# Delete everything created for the project (run in AWS CloudShell).
set -euo pipefail

if aws eks describe-cluster --region us-east-1 --name restaurant > /dev/null 2>&1; then

# 1. Stop ArgoCD from recreating resources
kubectl delete application restaurant -n argocd --ignore-not-found
# 2. Delete the app: this also removes its AWS Load Balancer
kubectl delete namespace restaurant --ignore-not-found
# Grafana also has its own Load Balancer
kubectl delete namespace monitoring --ignore-not-found
sleep 60
fi
# 3. Delete the node group, then the cluster and VPC. CloudFormation runs server
#    side, so it goes on even if CloudShell disconnects (rerun the script then).
for stack in eksctl-restaurant-nodegroup-workers eksctl-restaurant-cluster; do
  # eksctl enables termination protection on its stacks
  if aws cloudformation describe-stacks --region us-east-1 --stack-name "$stack" > /dev/null 2>&1; then
    aws cloudformation update-termination-protection --region us-east-1 \
      --stack-name "$stack" --no-enable-termination-protection > /dev/null
    aws cloudformation delete-stack --region us-east-1 --stack-name "$stack"
    aws cloudformation wait stack-delete-complete --region us-east-1 --stack-name "$stack"
    echo "$stack deleted"
  fi
done
# 4. Check that nothing is left
aws eks list-clusters --region us-east-1
