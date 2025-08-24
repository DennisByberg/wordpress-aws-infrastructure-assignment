#!/bin/bash
# Safe for public repos - uses AWS CLI credentials, no secrets exposed

# Default values
STACK_NAME=${1:-"wordpress-lamp-stack"}
REGION=${2:-"eu-north-1"}

echo "Deleting stack: $STACK_NAME in $REGION"

# Check if stack exists
STACK_STATUS=$(aws cloudformation describe-stacks \
    --stack-name $STACK_NAME \
    --region $REGION \
    --query 'Stacks[0].StackStatus' \
    --output text 2>/dev/null || echo "DOES_NOT_EXIST")

if [ "$STACK_STATUS" = "DOES_NOT_EXIST" ]; then
    echo "Stack '$STACK_NAME' does not exist"
    exit 0
fi

# Delete stack
echo "Deleting stack..."
aws cloudformation delete-stack \
    --stack-name "$STACK_NAME" \
    --region "$REGION"

echo "Stack deletion initiated. Check AWS console for progress."