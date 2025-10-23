#!/bin/bash

aws cloudformation create-stack \
  --stack-name my-eks-stack \
  --template-body file://CreateEKS \
  --parameters \
    ParameterKey=VpcId,ParameterValue=vpc-055332bc529968a95 \
    ParameterKey=SubnetIds,ParameterValue=subnet-070a9a3958a7c0f9f\\,subnet-03655f1f210594b54\\,subnet-00b96229e2a00aa11 \
    ParameterKey=ClusterName,ParameterValue=my-eks-cluster \
    ParameterKey=NodeInstanceType,ParameterValue=t3.micro \
  --capabilities CAPABILITY_IAM

echo "Stack creation initiated. Monitor progress with:"
echo "aws cloudformation describe-stacks --stack-name my-eks-stack --query 'Stacks[0].StackStatus'"