#!/bin/bash

CLUSTER_NAME=${1:-my-eks-cluster}
REGION=${2:-us-west-2}

echo "Verifying EKS cluster: $CLUSTER_NAME in region: $REGION"

# Update kubeconfig
echo "1. Updating kubeconfig..."
aws eks update-kubeconfig --region $REGION --name $CLUSTER_NAME

# Check cluster status
echo "2. Checking cluster status..."
kubectl get nodes -o wide

# Check system pods
echo "3. Checking system pods..."
kubectl get pods -n kube-system

# Check addons
echo "4. Checking EKS addons..."
aws eks describe-addon --cluster-name $CLUSTER_NAME --addon-name coredns --region $REGION --query 'addon.status'
aws eks describe-addon --cluster-name $CLUSTER_NAME --addon-name kube-proxy --region $REGION --query 'addon.status'
aws eks describe-addon --cluster-name $CLUSTER_NAME --addon-name vpc-cni --region $REGION --query 'addon.status'
aws eks describe-addon --cluster-name $CLUSTER_NAME --addon-name aws-ebs-csi-driver --region $REGION --query 'addon.status'

# Deploy test pod
echo "5. Deploying test pod..."
kubectl run test-pod --image=nginx --restart=Never
kubectl wait --for=condition=Ready pod/test-pod --timeout=60s

# Check pod status
echo "6. Test pod status..."
kubectl get pod test-pod -o wide

# Cleanup test pod
kubectl delete pod test-pod

echo "Cluster verification complete!"