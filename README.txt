EKS CLUSTER DEPLOYMENT GUIDE
============================

OVERVIEW
--------
This guide documents the complete process of creating a production-ready EKS cluster using CloudFormation with proper testing and validation.

PREREQUISITES
-------------
- AWS CLI configured with appropriate permissions
- kubectl installed
- Existing VPC with subnets in multiple availability zones

DEPLOYMENT STEPS
----------------

1. TEMPLATE DEVELOPMENT
   - Created CloudFormation template (CreateEKS) for EKS cluster
   - Configured for 3 availability zones with proper dependencies
   - Added CloudWatch logging for all log types (api, audit, authenticator, controllerManager, scheduler)

2. INFRASTRUCTURE DISCOVERY
   - Found available VPC: vpc-0fff84319ef17ea3c
   - Selected 3 subnets across different AZs:
     * subnet-0eb69ce56f1679fb3 (us-east-1a)
     * subnet-0f17d1fb914e84bf5 (us-east-1b)
     * subnet-03a357fc40bdbf201 (us-east-1c)

3. INSTANCE TYPE OPTIMIZATION
   - Started with t3.micro (4 pods max) - caused pod scheduling issues
   - Upgraded to t3.small (11 pods max)
   - Upgraded to t3.xlarge (58 pods max, 16GB RAM)
   - Final choice: m4.large (29 pods max, 8GB RAM) for cost optimization

4. TEMPLATE FIXES APPLIED
   - Removed non-existent AmazonEBSCSIDriverPolicy
   - Fixed dependency order: All addons depend on EKSNodeGroup (not EKSCluster)
   - Removed version pinning for addons to avoid compatibility issues
   - Added proper resource creation sequence

5. CLOUDWATCH LOGGING SETUP
   - Verified CloudWatch Logs service availability
   - Created log group: /aws/eks/my-eks-cluster/cluster
   - Enabled all EKS log types in template

6. DEPLOYMENT COMMAND
   aws cloudformation create-stack \
     --stack-name my-eks-stack \
     --template-body file://CreateEKS \
     --parameters \
       ParameterKey=VpcId,ParameterValue=vpc-0fff84319ef17ea3c \
       ParameterKey=SubnetIds,ParameterValue=subnet-0eb69ce56f1679fb3,subnet-0f17d1fb914e84bf5,subnet-03a357fc40bdbf201 \
       ParameterKey=ClusterName,ParameterValue=my-eks-cluster \
       ParameterKey=NodeInstanceType,ParameterValue=m4.large \
     --capabilities CAPABILITY_IAM

CLUSTER HEALTH VERIFICATION
---------------------------

1. STACK STATUS CHECK
   aws cloudformation describe-stacks --stack-name my-eks-stack --query 'Stacks[0].StackStatus'
   Result: CREATE_COMPLETE

2. CLUSTER STATUS CHECK
   aws eks describe-cluster --name my-eks-cluster --query 'cluster.status'
   Result: ACTIVE

3. NODE VERIFICATION
   kubectl get nodes
   Results:
   - 3 nodes Ready across 3 AZs
   - All running Kubernetes v1.32.3-eks-473151a
   - m4.large instances with 2 vCPUs, 8GB RAM each

4. SYSTEM PODS VERIFICATION
   kubectl get pods -n kube-system
   Results:
   - CoreDNS: 2/2 pods Running
   - VPC CNI (aws-node): 3/3 pods Running  
   - Kube-proxy: 3/3 pods Running
   - EBS CSI Controller: 2/2 pods Running
   - EBS CSI Node: 3/3 pods Running

5. ADDON STATUS VERIFICATION
   For each addon (coredns, kube-proxy, vpc-cni, aws-ebs-csi-driver):
   aws eks describe-addon --cluster-name my-eks-cluster --addon-name [addon-name] --query 'addon.status'
   Results: All addons ACTIVE

6. WORKLOAD TEST - EXECUTED
   Commands:
   kubectl run test-nginx --image=nginx --restart=Never
   kubectl wait --for=condition=Ready pod/test-nginx --timeout=60s
   kubectl get pod test-nginx -o wide
   kubectl exec test-nginx -- curl -s localhost:80
   kubectl logs test-nginx
   kubectl delete pod test-nginx
   
   Results:
   - Pod created successfully: test-nginx
   - Pod became Ready in 5 seconds
   - Scheduled on node: ip-172-31-1-238.ec2.internal (us-east-1a)
   - Pod IP assigned: 172.31.0.133
   - NGINX service responding correctly (HTTP 200)
   - Pod logs showing successful startup and request handling
   - Pod cleanup completed successfully
   
   VALIDATION: ✅ CLUSTER CAN SUCCESSFULLY RUN WORKLOADS

7. PUBLIC SERVICE EXPOSURE TEST - EXECUTED
   Commands:
   kubectl create deployment test-web --image=nginx --replicas=2
   kubectl wait --for=condition=available --timeout=60s deployment/test-web
   kubectl expose deployment test-web --type=LoadBalancer --port=80 --target-port=80
   kubectl get service test-web -o wide
   curl -s http://[LoadBalancer-URL]
   kubectl delete service test-web && kubectl delete deployment test-web
   
   Results:
   - Deployment created successfully: test-web (2 replicas)
   - Pods distributed across nodes: ip-172-31-88-3.ec2.internal, ip-172-31-1-238.ec2.internal
   - LoadBalancer service created: a0c035d4545804b0981a6c4cf889b530-1822569883.us-east-1.elb.amazonaws.com
   - AWS ELB provisioned successfully in ~90 seconds
   - Public internet access confirmed: HTTP 200 response
   - Service endpoints: 172.31.80.108:80, 172.31.2.18:80
   - NodePort assigned: 31968/TCP
   - DNS resolution working correctly
   - Resource cleanup completed successfully
   
   VALIDATION: ✅ CLUSTER CAN EXPOSE SERVICES TO PUBLIC INTERNET

8. CLOUDWATCH LOGS VERIFICATION
   aws logs describe-log-groups --log-group-name-prefix "/aws/eks/my-eks-cluster"
   Result: Log group active and receiving logs

TROUBLESHOOTING RESOLVED
------------------------

1. ADDON DEGRADATION ISSUE
   Problem: CoreDNS addon was DEGRADED due to insufficient nodes
   Solution: Updated addon without version pinning
   Command: aws eks update-addon --cluster-name my-eks-cluster --addon-name coredns --resolve-conflicts OVERWRITE

2. POD CAPACITY ISSUE
   Problem: EBS CSI controller pod pending due to t3.micro 4-pod limit
   Solution: Upgraded to m4.large (29 pods per node)

3. DEPENDENCY ISSUES
   Problem: Circular dependencies between nodegroup and addons
   Solution: Made all addons depend on EKSNodeGroup completion

FINAL CLUSTER CONFIGURATION
---------------------------
- Cluster Name: my-eks-cluster
- Kubernetes Version: 1.32
- Nodes: 3 x m4.large (2 vCPUs, 8GB RAM each)
- Availability Zones: us-east-1a, us-east-1b, us-east-1c
- Pod Capacity: Up to 29 pods per node
- CloudWatch Logging: Enabled for all log types
- Addons: CoreDNS, kube-proxy, VPC CNI, EBS CSI Driver (all ACTIVE)

VERIFICATION SCRIPT
-------------------
Created verify-cluster.sh for automated health checks:
- Updates kubeconfig
- Checks node status
- Verifies system pods
- Tests addon status
- Deploys test workload

DEPLOYMENT TIME
---------------
Total deployment time: ~15-20 minutes
- Cluster creation: ~10 minutes
- Node group creation: ~5-10 minutes
- Addon deployment: ~2-3 minutes

STATUS: CLUSTER FULLY OPERATIONAL AND READY FOR WORKLOADS