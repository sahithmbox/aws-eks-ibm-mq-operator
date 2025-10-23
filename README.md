# AWS EKS Cluster with IBM MQ Operator

This repository contains CloudFormation templates and deployment guides for creating a production-ready Amazon EKS cluster and installing IBM MQ Operator.

## 📋 Project Overview

- **EKS Cluster**: Production-ready Kubernetes cluster on AWS
- **IBM MQ Operator**: Enterprise messaging solution deployment
- **Infrastructure as Code**: CloudFormation templates
- **Comprehensive Documentation**: Step-by-step guides and troubleshooting

## 🏗️ Architecture

- **Kubernetes Version**: 1.32
- **Node Configuration**: 3 x m4.large instances (2 vCPUs, 8GB RAM each)
- **Availability Zones**: Multi-AZ deployment (us-east-1a, us-east-1b, us-east-1c)
- **Networking**: VPC with public/private subnets
- **Storage**: EBS CSI Driver for persistent volumes
- **Load Balancing**: AWS Load Balancer Controller for Ingress

## 📁 Repository Structure

```
AWS-EKS/
├── CreateEKS                 # CloudFormation template for EKS cluster
├── README.txt               # Original EKS deployment documentation
├── mqreadme.txt            # IBM MQ Operator installation guide
├── deploy.sh               # EKS cluster deployment script
├── verify-cluster.sh       # Cluster health verification script
└── README.md              # This file
```

## 🚀 Quick Start

### 1. Deploy EKS Cluster

```bash
# Deploy using CloudFormation
aws cloudformation create-stack \
  --stack-name my-eks-stack \
  --template-body file://CreateEKS \
  --parameters \
    ParameterKey=VpcId,ParameterValue=vpc-0fff84319ef17ea3c \
    ParameterKey=SubnetIds,ParameterValue=subnet-0eb69ce56f1679fb3,subnet-0f17d1fb914e84bf5,subnet-03a357fc40bdbf201 \
    ParameterKey=ClusterName,ParameterValue=my-eks-cluster \
    ParameterKey=NodeInstanceType,ParameterValue=m4.large \
  --capabilities CAPABILITY_IAM
```

### 2. Verify Cluster

```bash
# Update kubeconfig
aws eks update-kubeconfig --region us-east-1 --name my-eks-cluster

# Run verification script
./verify-cluster.sh
```

### 3. Install IBM MQ Operator

Follow the detailed guide in [mqreadme.txt](mqreadme.txt) for complete IBM MQ Operator installation.

## 📖 Documentation

- **[README.txt](README.txt)**: Complete EKS cluster deployment guide with troubleshooting
- **[mqreadme.txt](mqreadme.txt)**: Step-by-step IBM MQ Operator installation guide
- **[CreateEKS](CreateEKS)**: CloudFormation template with inline documentation

## ✅ Validation Results

### EKS Cluster Status
- ✅ 3 nodes across multiple AZs
- ✅ All system pods running (CoreDNS, VPC CNI, EBS CSI)
- ✅ Workload deployment tested
- ✅ Public service exposure verified
- ✅ CloudWatch logging enabled

### IBM MQ Operator Features
- ✅ Webhook validation
- ✅ Custom Resource Definitions (CRDs)
- ✅ Queue Manager deployment
- ✅ Ingress configuration for web console
- ✅ LoadBalancer support for client connections

## 🔧 Prerequisites

- AWS CLI configured with appropriate permissions
- kubectl installed and configured
- Helm v3.x
- OpenSSL command line tool
- eksctl (for Load Balancer Controller setup)

## 🛠️ Key Components

### CloudFormation Resources
- EKS Cluster with CloudWatch logging
- IAM roles and policies
- Node groups with auto-scaling
- EKS addons (CoreDNS, VPC CNI, EBS CSI, kube-proxy)

### IBM MQ Operator Components
- Operator deployment with webhook validation
- QueueManager Custom Resource Definition
- TLS certificate management
- AWS Load Balancer Controller integration
- Ingress configuration for external access

## 📊 Resource Requirements

| Component | CPU | Memory | Storage |
|-----------|-----|--------|---------|
| EKS Control Plane | Managed by AWS | Managed by AWS | Managed by AWS |
| Worker Nodes (3x) | 2 vCPUs each | 8GB RAM each | 20GB EBS each |
| IBM MQ Operator | 1 CPU | 1GB RAM | - |
| Queue Manager | 1 CPU | 2GB RAM | Configurable |

## 🔍 Troubleshooting

Common issues and solutions are documented in:
- EKS issues: See [README.txt](README.txt) troubleshooting section
- MQ Operator issues: See [mqreadme.txt](mqreadme.txt) troubleshooting guide

## 📝 License

This project is for educational and demonstration purposes. Please refer to AWS and IBM licensing terms for production use.

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Test thoroughly
5. Submit a pull request

## 📞 Support

For issues related to:
- **AWS EKS**: Refer to AWS documentation and support
- **IBM MQ**: Refer to IBM documentation and support
- **This Repository**: Create an issue in this repository

---

**Last Updated**: October 2024  
**Tested With**: Kubernetes v1.32, IBM MQ Operator v3.6.0