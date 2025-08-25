#!/bin/bash

STACK_NAME=${1:-"wordpress-lamp-stack"}
REGION=${2:-"eu-north-1"}

# Get database endpoint
DB_ENDPOINT=$(aws cloudformation describe-stacks \
    --stack-name $STACK_NAME \
    --region $REGION \
    --query 'Stacks[0].Outputs[?OutputKey==`DatabaseEndpoint`].OutputValue' \
    --output text)

echo "Database Endpoint: $DB_ENDPOINT"
echo "Username: admin"
echo "Database: wordpressdb"
echo ""
echo "Connect to database with:"
echo "mysql -h $DB_ENDPOINT -u admin -p"