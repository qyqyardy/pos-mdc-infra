# POS MDC Infrastructure (IaC)

![Terraform](https://img.shields.io/badge/terraform-%235835CC.svg?style=for-the-badge\&logo=terraform\&logoColor=white)
![Google Cloud](https://img.shields.io/badge/GoogleCloud-%234285F4.svg?style=for-the-badge\&logo=google-cloud\&logoColor=white)

## Overview

**`pos-mdc-infra`** is the centralized Infrastructure as Code (IaC) repository for managing the Point of Sale (POS) system on Google Cloud Platform (GCP). Built entirely with Terraform, it provisions and orchestrates core infrastructure components to ensure a scalable, reproducible, and secure environment.

This repository serves as the single source of truth for infrastructure configuration, enabling consistent deployments across environments while adhering to DevSecOps best practices.

### Managed Resources

* **Serverless Compute**

  * Google Cloud Run services for the Frontend and Directus Backend.
* **Virtual Machines**

  * Google Compute Engine instances.
* **Networking**

  * Virtual Private Cloud (VPC) and network configurations.
* **Secure CI/CD**

  * Keyless authentication via Workload Identity Federation (WIF) for GitHub Actions.
* **Remote State Management**

  * Google Cloud Storage (GCS) backend with versioning enabled.

---

## Repository Structure

This repository follows Terraform best practices by separating reusable modules from executable environments.

```text
pos-mdc-infra/
├── modules/                      # Reusable infrastructure templates
│   ├── cloudrun/                 # Cloud Run module
│   ├── compute/                  # Compute Engine (VM) module
│   └── network/                  # VPC and networking module
│
└── environments/                 # Executable environment configurations
    ├── staging/                  # Staging environment
    │   ├── backend.tf            # GCS remote state configuration
    │   ├── cicd.tf               # Workload Identity Federation setup
    │   ├── main.tf               # Resource definitions
    │   ├── outputs.tf            # Output values (URLs, IPs)
    │   ├── provider.tf           # GCP provider configuration
    │   ├── terraform.tfvars      # Environment-specific variables
    │   └── variables.tf          # Variable declarations
    │
    └── prod/                     # Production environment (planned)
```

---

## Key Features

### 1. Modular Design

Infrastructure is composed of reusable modules, simplifying maintenance and enabling rapid provisioning of new environments.

### 2. Workload Identity Federation (WIF)

Implements secure, keyless authentication for GitHub Actions. This removes the need to store long-lived Service Account keys in GitHub Secrets.

### 3. Remote State Protection

Terraform state is stored in a GCS bucket (`pos-mdc-tfstate`) with versioning enabled to prevent accidental data loss and enable rollback.

### 4. Separation of Concerns

* **Terraform:** Manages infrastructure configuration such as CPU, memory, networking, IAM, and environment variables.
* **CI/CD Pipelines:** Handle container builds, image tagging, and application deployments.

---

## Prerequisites

Ensure the following tools and permissions are available before interacting with this repository.

### Required Tools

* **Terraform** (v1.5 or later)
  https://developer.hashicorp.com/terraform/downloads

* **Google Cloud CLI (`gcloud`)**
  https://cloud.google.com/sdk/docs/install

### Required Permissions

Proper IAM roles on the **`pos-mdc`** GCP project, such as:

* Project Editor or Owner (initial setup)
* IAM Admin
* Service Account Admin
* Storage Admin

---

## Getting Started

### 1. Authenticate with Google Cloud

```bash
gcloud auth application-default login
gcloud config set project pos-mdc
```

### 2. Initialize Terraform

Navigate to the desired environment and initialize Terraform:

```bash
cd environments/staging
terraform init
```

### 3. Review the Execution Plan

```bash
terraform plan
```

### 4. Apply the Configuration

```bash
terraform apply
```

---

## Managing CI/CD Access (Workload Identity Federation)

To allow a new GitHub repository to deploy using GitHub Actions:

1. Open the configuration file:

```bash
environments/staging/terraform.tfvars
```

or

```bash
environments/staging/variables.tf
```

2. Add the repository to the `allowed_github_repos` list:

```hcl
variable "allowed_github_repos" {
  default = [
    "northstar-app/mdc-kiosk-fe",
    "northstar-app/new-awesome-service" # Add new repository here
  ]
}
```

3. Apply the changes:

```bash
terraform apply
```

The repository will immediately gain access through the existing Workload Identity Pool.

---

## Terraform State Management

| Attribute   | Configuration                                     |
| ----------- | ------------------------------------------------- |
| Backend     | Google Cloud Storage (GCS)                        |
| Bucket Name | `pos-mdc-tfstate`                                 |
| Versioning  | Enabled                                           |
| Purpose     | Secure and recoverable Terraform state management |

---

## Cloud Run Deployment Strategy

To prevent Terraform from overriding application deployments, the Cloud Run configuration ignores changes to container images:

```hcl
lifecycle {
  ignore_changes = [
    template[0].containers[0].image
  ]
}
```

This ensures:

* CI/CD pipelines control image releases.
* Terraform maintains infrastructure integrity.

---

## Environment Variables Policy

* All application environment variables are managed within Terraform (`main.tf`).
* CI/CD pipelines **must not** overwrite these variables during deployment.
* This guarantees configuration consistency across environments.

---

## Best Practices

* Always run `terraform plan` before `terraform apply`.
* Use separate environments for staging and production.
* Follow the principle of least privilege for IAM roles.
* Enable bucket versioning and audit logging for Terraform state.
* Use pull requests and peer reviews for all infrastructure changes.
* Protect the main branch with approval requirements.
* Use consistent naming conventions and tagging.

---

## Future Enhancements

* Production (`prod`) environment implementation.
* Policy-as-Code integration using OPA or Terraform Validator.
* Security and compliance scanning.
* Monitoring and alerting via Google Cloud Operations Suite.
* Cost optimization with budgets and alerts.
* Automated documentation and drift detection.

---

## Maintainer

**Lazwardi Rizki Assidiq**
System Engineer | DevSecOps

---

## License

This project is intended for internal organizational use. Licensing terms may be defined as required.
