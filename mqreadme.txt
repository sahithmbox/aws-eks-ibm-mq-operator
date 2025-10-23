IBM MQ OPERATOR INSTALLATION ON EKS CLUSTER
===========================================

OVERVIEW
--------
This guide provides step-by-step instructions to install IBM MQ Operator on the existing EKS cluster (my-eks-cluster) created via CloudFormation.

PREREQUISITES VERIFICATION
--------------------------
✅ EKS Cluster: my-eks-cluster (Kubernetes v1.32)
✅ Nodes: 3 x m4.large (2 vCPUs, 8GB RAM each)
✅ Pod Capacity: 29 pods per node (sufficient for MQ Operator)
✅ Storage: EBS CSI Driver addon installed
✅ Networking: VPC CNI addon installed

ADDITIONAL REQUIREMENTS
-----------------------
- Helm v3.x installed
- OpenSSL command line tool
- base64 command line tool
- kubectl configured for my-eks-cluster

STEP 1: EKS CLUSTER PREPARATION
===============================

1.1 UPDATE KUBECONFIG
---------------------
aws eks update-kubeconfig --region us-east-1 --name my-eks-cluster

1.2 VERIFY CLUSTER ACCESS
-------------------------
kubectl cluster-info
kubectl get nodes

Expected Output:
- 3 nodes in Ready state
- Kubernetes master running at cluster endpoint

1.3 VERIFY REQUIRED ADDONS
--------------------------
kubectl get pods -n kube-system | grep -E "(ebs-csi|coredns|aws-node)"

Expected Output:
- aws-ebs-csi-controller: 2/2 Running
- aws-ebs-csi-node: 3/3 Running  
- coredns: 2/2 Running
- aws-node (VPC CNI): 3/3 Running

STEP 2: AWS LOAD BALANCER CONTROLLER INSTALLATION
=================================================

⚠️  CRITICAL: Required for IBM MQ Operator Ingress functionality

2.1 CREATE IAM POLICY FOR LOAD BALANCER CONTROLLER
--------------------------------------------------
curl -o iam_policy.json https://raw.githubusercontent.com/kubernetes-sigs/aws-load-balancer-controller/v2.7.2/docs/install/iam_policy.json

aws iam create-policy \
    --policy-name AWSLoadBalancerControllerIAMPolicy \
    --policy-document file://iam_policy.json

2.2 CREATE IAM ROLE AND SERVICE ACCOUNT
---------------------------------------
eksctl create iamserviceaccount \
  --cluster=my-eks-cluster \
  --namespace=kube-system \
  --name=aws-load-balancer-controller \
  --role-name AmazonEKSLoadBalancerControllerRole \
  --attach-policy-arn=arn:aws:iam::$(aws sts get-caller-identity --query Account --output text):policy/AWSLoadBalancerControllerIAMPolicy \
  --approve

2.3 INSTALL AWS LOAD BALANCER CONTROLLER
----------------------------------------
helm repo add eks https://aws.github.io/eks-charts
helm repo update

helm install aws-load-balancer-controller eks/aws-load-balancer-controller \
  -n kube-system \
  --set clusterName=my-eks-cluster \
  --set serviceAccount.create=false \
  --set serviceAccount.name=aws-load-balancer-controller

2.4 VERIFY LOAD BALANCER CONTROLLER
-----------------------------------
kubectl get deployment -n kube-system aws-load-balancer-controller

Expected Output:
- aws-load-balancer-controller: 2/2 Ready

STEP 3: NAMESPACE PREPARATION
=============================

3.1 CREATE IBM MQ NAMESPACE
---------------------------
kubectl create namespace ibm-mq

3.2 SET DEFAULT NAMESPACE CONTEXT
---------------------------------
kubectl config set-context --current --namespace=ibm-mq

3.3 VERIFY NAMESPACE
-------------------
kubectl get namespace ibm-mq

STEP 4: TLS CERTIFICATE GENERATION FOR WEBHOOK
==============================================

⚠️  CRITICAL: IBM MQ Operator requires TLS certificates for validating webhook

4.1 GENERATE CA PRIVATE KEY
---------------------------
openssl genpkey -algorithm rsa -pkeyopt rsa_keygen_bits:4096 -out ca.key

4.2 CREATE SELF-SIGNED CA CERTIFICATE
-------------------------------------
openssl req -x509 -new -nodes -key ca.key -sha512 -days 120 -subj "/CN=example-selfsigned-ca" -out ca.crt

4.3 GENERATE WEBHOOK PRIVATE KEY AND CSR
----------------------------------------
openssl req -new -nodes -addext 'subjectAltName=DNS:ibm-mq-operator-webhook.ibm-mq.svc' -subj '/CN=example-webhook' -out example-webhook.csr -newkey rsa:4096 -keyout example-webhook.key

4.4 SIGN WEBHOOK CERTIFICATE
----------------------------
openssl x509 -req -in example-webhook.csr -CA ca.crt -CAkey ca.key -CAcreateserial -out example-webhook.crt -days 120 -sha512 -copy_extensions copy

4.5 CREATE KUBERNETES TLS SECRET
--------------------------------
kubectl create secret tls ibm-mq-operator-service-cert -n ibm-mq --key=example-webhook.key --cert=example-webhook.crt

4.6 GENERATE CA BUNDLE FOR HELM
-------------------------------
CA_BUNDLE=$(openssl x509 -in ca.crt | base64 | tr -d '\n')
echo "CA Bundle length: ${#CA_BUNDLE}"

STEP 5: IBM MQ OPERATOR INSTALLATION
====================================

5.1 CLONE IBM MQ OPERATOR REPOSITORY
------------------------------------
git clone https://github.com/IBM/ibm-mq-operator.git
cd ibm-mq-operator/mq-operator-eks-preview-2025/chart

5.2 VERIFY HELM CHART
---------------------
helm lint .

Expected Output: No errors or warnings

5.3 INSTALL IBM MQ OPERATOR VIA HELM
------------------------------------
helm install ibm-mq-operator --namespace ibm-mq --set operator.webhook.caBundle=$CA_BUNDLE .

5.4 VERIFY OPERATOR INSTALLATION
--------------------------------
kubectl get pods -n ibm-mq -l app.kubernetes.io/name=ibm-mq

Expected Output:
- ibm-mq-operator-xxx: 1/1 Running

5.5 CHECK OPERATOR LOGS
-----------------------
kubectl logs -n ibm-mq -l app.kubernetes.io/name=ibm-mq --tail=50

Expected Output: No error messages, successful startup logs

STEP 6: VALIDATE CUSTOM RESOURCE DEFINITIONS
============================================

6.1 VERIFY QUEUEMANAGER CRD
---------------------------
kubectl get crd queuemanagers.mq.ibm.com

Expected Output:
- queuemanagers.mq.ibm.com CRD exists

6.2 CHECK CRD DETAILS
--------------------
kubectl describe crd queuemanagers.mq.ibm.com

Expected Output: CRD with v1beta1 version available

STEP 7: WEBHOOK VALIDATION TEST
===============================

7.1 CREATE TEST QUEUEMANAGER YAML
---------------------------------
cat > test-qm-validation.yaml << EOF
apiVersion: mq.ibm.com/v1beta1
kind: QueueManager
metadata:
  name: validation-test
spec:
  version: 9.4.3.0-r1
  license:
    accept: false
    license: L-NUUP-23NH8Y
  queueManager:
    name: "INVALID_NAME_TOO_LONG_FOR_TESTING_WEBHOOK"
EOF

7.2 TEST WEBHOOK VALIDATION
---------------------------
kubectl apply -f test-qm-validation.yaml -n ibm-mq

Expected Output: Validation error (webhook working correctly)

7.3 CLEANUP TEST RESOURCE
-------------------------
rm test-qm-validation.yaml

STEP 8: DEPLOY SAMPLE QUEUEMANAGER
==================================

8.1 CREATE VALID QUEUEMANAGER
-----------------------------
cat > mq-quickstart.yaml << EOF
apiVersion: mq.ibm.com/v1beta1
kind: QueueManager
metadata:
  name: quickstart
  annotations:
    com.ibm.mq/write-defaults-spec: 'false'
spec:
  version: 9.4.3.0-r1
  license:
    accept: true
    license: L-NUUP-23NH8Y
  queueManager:
    name: "QUICKSTART"
    storage:
      queueManager:
        type: ephemeral
    route:
      enabled: false
    metrics:
      serviceMonitor:
        enabled: false
  web:
    enabled: true
    route:
      enabled: false
EOF

8.2 DEPLOY QUEUEMANAGER
-----------------------
kubectl apply -f mq-quickstart.yaml -n ibm-mq

8.3 MONITOR QUEUEMANAGER DEPLOYMENT
----------------------------------
kubectl get queuemanager quickstart -n ibm-mq -w

Expected Output: Phase transitions from Pending → Running

8.4 VERIFY QUEUEMANAGER PODS
----------------------------
kubectl get pods -n ibm-mq -l app.kubernetes.io/instance=quickstart

Expected Output:
- quickstart-ibm-mq-xxx: 1/1 Running

STEP 9: COMPREHENSIVE VALIDATION
================================

9.1 OPERATOR STATUS CHECK
-------------------------
kubectl get deployment ibm-mq-operator -n ibm-mq

Expected Output:
- ibm-mq-operator: 1/1 Ready

9.2 QUEUEMANAGER STATUS CHECK
----------------------------
kubectl get queuemanager -n ibm-mq

Expected Output:
- quickstart: Phase=Running

9.3 SERVICE VERIFICATION
-----------------------
kubectl get services -n ibm-mq

Expected Output:
- quickstart-ibm-mq service exists

9.4 RESOURCE UTILIZATION CHECK
------------------------------
kubectl top nodes
kubectl top pods -n ibm-mq

Expected Output: Resource usage within node capacity

STEP 10: INGRESS CONFIGURATION (OPTIONAL)
=========================================

10.1 CREATE ACM CERTIFICATE (IF NEEDED)
---------------------------------------
# Generate certificate for ACM
openssl req -new -nodes -out example-qm.csr -newkey rsa:4096 -keyout example-qm.key -subj '/CN=example-qm.com'
openssl x509 -req -in example-qm.csr -CA ca.crt -CAkey ca.key -CAcreateserial -out example-qm.crt -days 7 -sha512

# Import to ACM
aws acm import-certificate --certificate fileb://example-qm.crt --certificate-chain fileb://ca.crt --private-key fileb://example-qm.key

10.2 CREATE INGRESS FOR MQ CONSOLE
----------------------------------
cat > mq-ingress.yaml << EOF
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: quickstart-mq-ingress
  namespace: ibm-mq
  annotations:
    kubernetes.io/ingress.class: alb
    alb.ingress.kubernetes.io/scheme: internet-facing
    alb.ingress.kubernetes.io/target-type: ip
    alb.ingress.kubernetes.io/listen-ports: '[{"HTTPS":443}]'
    alb.ingress.kubernetes.io/certificate-arn: arn:aws:acm:us-east-1:ACCOUNT:certificate/CERT-ID
    alb.ingress.kubernetes.io/backend-protocol: HTTPS
spec:
  rules:
  - http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: quickstart-ibm-mq
            port:
              number: 9443
EOF

kubectl apply -f mq-ingress.yaml -n ibm-mq

TROUBLESHOOTING GUIDE
====================

COMMON ISSUES AND SOLUTIONS
---------------------------

1. OPERATOR POD CRASHLOOPBACKOFF
   Problem: Webhook certificate issues
   Solution: Recreate TLS secret with correct SAN
   Command: kubectl delete secret ibm-mq-operator-service-cert -n ibm-mq

2. QUEUEMANAGER STUCK IN PENDING
   Problem: Insufficient resources or storage issues
   Solution: Check node resources and EBS CSI driver
   Command: kubectl describe queuemanager quickstart -n ibm-mq

3. WEBHOOK VALIDATION ERRORS
   Problem: CA bundle mismatch
   Solution: Regenerate CA bundle and upgrade Helm release
   Command: helm upgrade ibm-mq-operator --set operator.webhook.caBundle=$CA_BUNDLE . -n ibm-mq

4. LOAD BALANCER CONTROLLER ISSUES
   Problem: Missing IAM permissions
   Solution: Verify IAM role and policies
   Command: kubectl logs -n kube-system -l app.kubernetes.io/name=aws-load-balancer-controller

VALIDATION CHECKLIST
====================

✅ EKS cluster accessible and healthy
✅ AWS Load Balancer Controller installed and running
✅ IBM MQ namespace created
✅ TLS certificates generated and secret created
✅ IBM MQ Operator pod running (1/1)
✅ QueueManager CRD installed
✅ Webhook validation working
✅ Sample QueueManager deployed and running
✅ MQ services accessible
✅ Resource utilization within limits

CLEANUP COMMANDS
================

# Remove QueueManager
kubectl delete queuemanager quickstart -n ibm-mq

# Remove Operator
helm uninstall ibm-mq-operator -n ibm-mq

# Remove namespace
kubectl delete namespace ibm-mq

# Remove Load Balancer Controller (if needed)
helm uninstall aws-load-balancer-controller -n kube-system

INSTALLATION TIME ESTIMATE
==========================
- Prerequisites setup: 5-10 minutes
- Load Balancer Controller: 5 minutes
- Certificate generation: 2 minutes
- Operator installation: 3-5 minutes
- QueueManager deployment: 2-3 minutes
- Total: 15-25 minutes

STATUS: READY FOR IBM MQ WORKLOADS ON EKS