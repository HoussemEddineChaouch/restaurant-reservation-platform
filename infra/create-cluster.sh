#!/usr/bin/env bash
# Create the EKS cluster (run in AWS CloudShell). Uses the existing Learner Lab IAM roles.
set -euo pipefail
cd "$(dirname "$0")"

role_arn() {
  aws iam list-roles --query "Roles[?contains(RoleName, '$1')].Arn | [0]" --output text
}
CLUSTER_ROLE=$(role_arn LabEksClusterRole)
NODE_ROLE=$(role_arn LabEksNodeRole)
if [ "$CLUSTER_ROLE" = "None" ] || [ "$NODE_ROLE" = "None" ]; then
  echo "Lab EKS roles not found" >&2
  exit 1
fi

cat > cluster.yaml <<YAML
apiVersion: eksctl.io/v1alpha5
kind: ClusterConfig
metadata:
  name: restaurant
  region: us-east-1
iam:
  serviceRoleARN: $CLUSTER_ROLE
vpc:
  nat:
    gateway: Disable   # nodes use public subnets, no NAT Gateway cost
managedNodeGroups:
  - name: workers
    instanceType: t3.medium
    desiredCapacity: 2
    minSize: 2
    maxSize: 3
    volumeSize: 20
    iam:
      instanceRoleARN: $NODE_ROLE
YAML

eksctl create cluster -f cluster.yaml
kubectl get nodes
