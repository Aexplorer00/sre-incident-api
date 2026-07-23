# SRE Incident API — CI/CD with GitHub Actions + OIDC

A production-grade FastAPI application deployed to AWS Lambda via a GitHub Actions pipeline
that uses **OIDC authentication** — no static AWS credentials stored anywhere!

## 🏗️ Project Structure
```
sre-incident-api/
├── app/
│   └── main.py                    # FastAPI application
├── terraform/
│   ├── main.tf                    # OIDC provider + Lambda + IAM roles
│   ├── variables.tf
│   └── outputs.tf
├── .github/
│   └── workflows/
│       └── deploy.yml             # GitHub Actions CI/CD pipeline
├── Dockerfile                     # Multi-stage, non-root build
├── requirements.txt
└── README.md
```

## 🔐 How OIDC Works in this Pipeline (The Core Concept)
```
1. Developer pushes code to GitHub
2. GitHub Actions starts the workflow
3. GitHub generates a short-lived JWT token for this specific run
   (contains: repo name, branch, actor, expiry)
4. The workflow calls AWS STS with that JWT token
5. AWS IAM validates the JWT against the GitHub OIDC Provider endpoint
6. If valid, AWS returns temporary credentials (15-min lifetime)
7. Terraform runs with those credentials — NO static keys ever stored!
```

## 🚀 Setup Steps (Do After Lunch!)

### Step 1: Create S3 bucket for Terraform state
```bash
aws s3 mb s3://YOUR-NAME-terraform-state-bucket --region us-east-1
aws dynamodb create-table \
  --table-name terraform-state-lock \
  --attribute-definitions AttributeName=LockID,AttributeType=S \
  --key-schema AttributeName=LockID,KeyType=HASH \
  --billing-mode PAY_PER_REQUEST \
  --region us-east-1
```

### Step 2: Update terraform/main.tf backend bucket name
Replace `YOUR-TERRAFORM-STATE-BUCKET` with your actual bucket name.

### Step 3: Bootstrap — run Terraform locally once
```bash
cd terraform
terraform init
terraform apply -var="github_repo=YOUR-GITHUB-USERNAME/sre-incident-api"
```
Copy the output `github_actions_role_arn`.

### Step 4: Add secret to GitHub repository
In GitHub → Settings → Secrets → Actions:
- Name: `AWS_ROLE_ARN`
- Value: (paste the role ARN from Step 3)

### Step 5: Push to GitHub and watch the pipeline run!
```bash
git init
git add .
git commit -m "feat: initial SRE Incident API with OIDC CI/CD"
git remote add origin https://github.com/YOUR-USERNAME/sre-incident-api.git
git push -u origin main
```

## 🧪 Testing the API
Once deployed, your Lambda URL will be in the Terraform output.
```bash
# Create an incident
curl -X POST <LAMBDA_URL>/incidents \
  -H "Content-Type: application/json" \
  -d '{"title": "High CPU on payment-service", "service": "payment", "severity": "P2_HIGH"}'

# List all incidents
curl <LAMBDA_URL>/incidents
```
