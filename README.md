# POS MDC Infrastructure (IaC)

![Terraform](https://img.shields.io/badge/terraform-%235835CC.svg?style=for-the-badge&logo=terraform&logoColor=white)
![Google Cloud](https://img.shields.io/badge/GoogleCloud-%234285F4.svg?style=for-the-badge&logo=google-cloud&logoColor=white)

## Overview

`pos-mdc-infra` is the centralized Infrastructure as Code (IaC) repository for managing the Point of Sale (POS) system on Google Cloud Platform (GCP). Built entirely with Terraform, it provisions and orchestrates the core infrastructure, ensuring a scalable, reproducible, and secure environment.

Currently, this repository manages:
- **Serverless Compute:** Google Cloud Run services (Frontend & Directus Backend).
- **Virtual Machines:** Google Compute Engine instances.
- **Secure CI/CD:** Keyless Workload Identity Federation (WIF) integration for GitHub Actions.
- **Remote State:** Google Cloud Storage (GCS) backend for state management.

## Repository Structure

We follow Terraform best practices by separating reusable "Modules" from executable "Environments":

```text
pos-mdc-infra/
├── modules/                      # Reusable infrastructure templates
│   ├── cloudrun/                 # Cloud Run module
│   ├── compute/                  # Compute Engine (VM) module
│   └── network/                  # VPC/Network module
└── environments/                 # Executable environments
    ├── staging/                  # Staging environment definitions
    │   ├── backend.tf            # GCS Remote State config
    │   ├── cicd.tf               # Workload Identity Federation setup
    │   ├── main.tf               # Main resource execution
    │   ├── outputs.tf            # Terminal outputs (URLs, IPs)
    │   ├── provider.tf           # GCP Provider config
    │   ├── terraform.tfvars      # Environment-specific values
    │   └── variables.tf          # Variable declarations
    └── prod/                     # (Future) Production environment
```

## Key Features

1. **Modular Design:** Infrastructure is composed of highly reusable modules, making it easy to spin up new environments.
2. **Workload Identity Federation (WIF):** Implements keyless authentication for GitHub Actions. Application repositories can deploy directly to Cloud Run without storing long-lived Service Account JSON keys in GitHub Secrets.
3. **State Protection:** Uses GCS (`pos-mdc-tfstate`) for remote state storage with versioning enabled to prevent data loss.
4. **Separation of Concerns:** Terraform controls the infrastructure configuration (CPU, Memory, Environment Variables), while CI/CD pipelines in application repositories handle code deployment and image tagging.

## Prerequisites

Before interacting with this repository, ensure you have:
- [Terraform](https://developer.hashicorp.com/terraform/downloads) (v1.5+ recommended)
- [Google Cloud CLI (`gcloud`)]([https://cloud.google.com/sdk/docs/install](https://cloud.google.com/sdk/docs/install))
- Proper IAM permissions on the GCP project (`pos-mdc`).

## Local Development & Usage

### 1. Authentication
Authenticate your local environment with GCP:
```bash
gcloud auth application-default login
gcloud config set project pos-mdc
```

### 2. Initialization
Navigate to the target environment and initialize Terraform to download providers and connect to the GCS backend:
```bash
cd environments/staging
terraform init
```

### 3. Plan & Apply
Always run a plan to review changes before applying:
```bash
terraform plan
```
If the plan looks correct, apply the changes:
```bash
terraform apply
```

## Managing CI/CD Access (WIF)

To allow a new GitHub repository to deploy to this infrastructure via GitHub Actions:
1. Open `environments/staging/variables.tf` (or `terraform.tfvars`).
2. Add the new repository name to the `allowed_github_repos` list:
   ```hcl
   variable "allowed_github_repos" {
     default = [
       "northstar-app/mdc-kiosk-fe",
       "northstar-app/new-awesome-service" # <-- Add new repo here
     ]
   }
   ```
3. Run `terraform apply`. The new repository will immediately be granted access to authenticate via the existing Workload Identity Pool.

## Important Notes
- **Cloud Run Image Management:** The Terraform `lifecycle` block is configured to `ignore_changes` on the Cloud Run container `image` attribute. This ensures Terraform does not overwrite new image deployments triggered by GitHub Actions. 
- **Environment Variables:** All application environment variables are managed directly within Terraform (`main.tf`). CI/CD pipelines should NOT overwrite these environment variables during deployment.
