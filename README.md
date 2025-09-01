# WordPress AWS Infrastructure Assignment

**Scalable WordPress infrastructure on AWS using Infrastructure as Code**

_CLO24 Assignment 1 - Campus Mölndal Yrkeshögskola_

![Architecture Overview](images/image-1.png)

## 🏗️ Architecture

- **Auto Scaling Group** - Scales EC2 instances based on CPU (1-6 instances)
- **Application Load Balancer** - Distributes traffic across instances
- **RDS MariaDB** - Managed database with automated backups
- **EFS Storage** - Shared WordPress files across all instances
- **Multi-AZ VPC** - High availability across 3 zones

## 🚀 Quick Start

```bash
# Clone and deploy
git clone https://github.com/DennisByberg/wordpress-aws-infrastructure-assignment.git
cd wordpress-aws-infrastructure-assignment

# Make scripts executable
chmod +x scripts/*.sh

# Deploy (10-15 minutes)
./scripts/deploy.sh

# Clean up when done
./scripts/cleanup.sh
```

## 🧪 Testing

```bash
# Test auto scaling
./scripts/stress.sh

# Connect to database
./scripts/connect-db.sh
```

## 📁 Structure

```
├── docs/             # Project documentation
├── images/           # Architecture diagrams and screenshots
├── scripts/          # Deployment and utility scripts
├── styles/           # CSS stylesheets for documentation
├── templates/        # CloudFormation template
└── README.md         # This file
```

## 🛡️ Security Features

- IAM roles (no hardcoded credentials)
- Security group isolation
- Network segmentation
- Encrypted parameters

## 💰 AWS Free Tier Optimized

- t3.micro EC2 instances
- db.t3.micro RDS
- Minimal EFS usage

## ⚠️ Important

**Change default passwords before production:**

- `RDSMasterPassword: ChangeMe789!`
- `WordPressDBPassword: ChangeMe456!`

## 📚 Documentation

Full project report: [docs/rapport.md](docs/rapport.md)
