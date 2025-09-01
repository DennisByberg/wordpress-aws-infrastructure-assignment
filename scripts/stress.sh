#!/bin/bash

STACK_NAME=${1:-"wordpress-lamp-stack"}
REGION=${2:-"eu-north-1"}

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}=== WordPress Auto Scaling Stress Test ===${NC}"
echo -e "${YELLOW}Stack: $STACK_NAME${NC}"
echo -e "${YELLOW}Region: $REGION${NC}"
echo ""

# Get ALB DNS name
echo -e "${BLUE}Fetching Load Balancer DNS name...${NC}"
ALB_DNS=$(aws cloudformation describe-stacks \
    --stack-name $STACK_NAME \
    --region $REGION \
    --query 'Stacks[0].Outputs[?OutputKey==`LoadBalancerDNS`].OutputValue' \
    --output text 2>/dev/null)

if [ -z "$ALB_DNS" ] || [ "$ALB_DNS" = "None" ]; then
    echo -e "${RED}Error: Could not get Load Balancer DNS name${NC}"
    echo "Make sure the stack is deployed and running"
    exit 1
fi

echo -e "${GREEN}Load Balancer URL: http://$ALB_DNS/${NC}"
echo ""

# Function to generate CPU-intensive load
generate_cpu_load() {
    local duration=$1
    local concurrent_processes=$2
    
    echo -e "${BLUE}Generating CPU load: $concurrent_processes processes for $duration seconds${NC}"
    
    # Start background processes that will consume CPU
    for ((i=1; i<=concurrent_processes; i++)); do
        {
            local end_time=$((SECONDS + duration))
            while [ $SECONDS -lt $end_time ]; do
                # Make rapid requests with no delay + download full page content
                curl -s "http://$ALB_DNS/" | wc -l > /dev/null
                curl -s "http://$ALB_DNS/wp-admin/" | wc -l > /dev/null
                curl -s "http://$ALB_DNS/wp-content/" | wc -l > /dev/null
                # Add some CPU-intensive work locally too
                echo "stress-test-$RANDOM" | md5sum > /dev/null
            done
        } &
    done
    
    # Monitor progress
    local start_time=$SECONDS
    while [ $((SECONDS - start_time)) -lt $duration ]; do
        local elapsed=$((SECONDS - start_time))
        local remaining=$((duration - elapsed))
        echo -e "${YELLOW}Running... ${elapsed}s elapsed, ${remaining}s remaining${NC}"
        sleep 10
    done
    
    # Wait for all background processes to finish
    wait
    echo -e "${GREEN}CPU load generation completed${NC}"
}

# Check current instance count
echo -e "${BLUE}Current Auto Scaling Group status:${NC}"
aws autoscaling describe-auto-scaling-groups \
    --region $REGION \
    --query "AutoScalingGroups[?contains(AutoScalingGroupName, '$STACK_NAME')].{Name:AutoScalingGroupName,Min:MinSize,Max:MaxSize,Desired:DesiredCapacity,Current:length(Instances)}" \
    --output table

echo ""
echo -e "${YELLOW}Starting intensive stress test to trigger auto scaling...${NC}"
echo -e "${YELLOW}This will create sustained CPU load above 70% threshold${NC}"
echo ""

# Phase 1: Warm up (30 seconds, 10 processes)
echo -e "${YELLOW}=== Phase 1: Warm Up ===${NC}"
generate_cpu_load 30 10

sleep 5

# Phase 2: Medium load (60 seconds, 20 processes)
echo -e "${YELLOW}=== Phase 2: Medium Load ===${NC}"
generate_cpu_load 60 20

echo ""
echo -e "${BLUE}Checking if scaling has been triggered...${NC}"
aws autoscaling describe-auto-scaling-groups \
    --region $REGION \
    --query "AutoScalingGroups[?contains(AutoScalingGroupName, '$STACK_NAME')].{Name:AutoScalingGroupName,Desired:DesiredCapacity,Current:length(Instances)}" \
    --output table

sleep 10

# Phase 3: Heavy load (120 seconds, 30 processes)
echo -e "${YELLOW}=== Phase 3: Heavy Load (Should trigger scaling) ===${NC}"
generate_cpu_load 120 30

sleep 15

# Phase 4: Maximum load (180 seconds, 50 processes)
echo -e "${YELLOW}=== Phase 4: Maximum Load ===${NC}"
generate_cpu_load 180 50

echo ""
echo -e "${BLUE}=== Final Results ===${NC}"

# Show final instance count
echo -e "${YELLOW}Final Auto Scaling Group status:${NC}"
aws autoscaling describe-auto-scaling-groups \
    --region $REGION \
    --query "AutoScalingGroups[?contains(AutoScalingGroupName, '$STACK_NAME')].{Name:AutoScalingGroupName,Min:MinSize,Max:MaxSize,Desired:DesiredCapacity,Current:length(Instances)}" \
    --output table

echo ""
echo -e "${YELLOW}Recent Auto Scaling activities:${NC}"
aws autoscaling describe-scaling-activities \
    --region $REGION \
    --auto-scaling-group-name $(aws autoscaling describe-auto-scaling-groups --region $REGION --query "AutoScalingGroups[?contains(AutoScalingGroupName, '$STACK_NAME')].AutoScalingGroupName" --output text) \
    --max-items 5 \
    --query 'Activities[].{Time:StartTime,Status:StatusCode,Description:Description}' \
    --output table

echo ""
echo -e "${GREEN}=== Stress Test Completed ===${NC}"
echo -e "${BLUE}Monitor CloudWatch for CPU metrics:${NC}"
echo "- Go to CloudWatch → Metrics → EC2 → By Auto Scaling Group"
echo "- Look for CPUUtilization metric"
echo ""
echo -e "${YELLOW}Note: New instances may take 5-10 minutes to launch and become healthy${NC}"