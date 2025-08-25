#!/bin/bash

# Default values
STACK_NAME=${1:-"wordpress-lamp-stack"}
REGION=${2:-"eu-north-1"}
TEMPLATE_PATH="./templates/main-template.yaml"

# Get current IP for SSH access
CURRENT_IP=$(curl -s https://checkip.amazonaws.com || echo "0.0.0.0")
SSH_CIDR="${CURRENT_IP}/32"

echo "Deploying $STACK_NAME to $REGION..."
echo "This will create RDS MariaDB instance (may take 10-15 minutes)..."

# Deploy the stack
aws cloudformation deploy \
    --template-file $TEMPLATE_PATH \
    --stack-name $STACK_NAME \
    --region $REGION \
    --parameter-overrides AllowedSSHCIDR=$SSH_CIDR \
    --capabilities CAPABILITY_NAMED_IAM \
    --no-fail-on-empty-changeset

echo -e "\n=== Stack Outputs ==="
aws cloudformation describe-stacks \
    --stack-name $STACK_NAME \
    --region $REGION \
    --query 'Stacks[0].Outputs[*].[OutputKey,OutputValue]' \
    --output table

echo -e "\n=== Database Connection Info ==="
echo "Use scripts/connect-db.sh to get database connection details"