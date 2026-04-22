# POS MDC Infrastructure (IaC)

![Terraform](https://img.shields.io/badge/terraform-%235835CC.svg?style=for-the-badge\&logo=terraform\&logoColor=white)
![Google Cloud](https://img.shields.io/badge/GoogleCloud-%234285F4.svg?style=for-the-badge\&logo=google-cloud\&logoColor=white)
![Ansible](https://img.shields.io/badge/ansible-%231A1918.svg?style=for-the-badge\&logo=ansible\&logoColor=white)

## Overview

**`pos-mdc-infra`** is the centralized Infrastructure as Code (IaC) repository for managing the Point of Sale (POS) system on Google Cloud Platform (GCP). Built with Terraform and Ansible, it provisions and orchestrates core infrastructure components to ensure a scalable, reproducible, and secure environment.

This repository serves as the single source of truth for infrastructure configuration, enabling consistent deployments across environments while adhering to DevSecOps best practices.

### Managed Resources

* **Serverless Compute**
  * Google Cloud Run services for the Frontend and Directus Backend (staging & production).
* **Virtual Machines**
  * Google Compute Engine instances for staging and production.
* **Networking**
  * Virtual Private Cloud (VPC), Cloud NAT, and Load Balancer configurations.
* **Load Balancing**
  * Shared Classic Application Load Balancer with host-based routing across all environments.
  * SSL/TLS termination via Let's Encrypt (managed by Ansible).
* **Secure CI/CD**
  * Keyless authentication via Workload Identity Federation (WIF) for GitHub Actions.
* **Remote State Management**
  * Google Cloud Storage (GCS) backend with versioning enabled per environment.

---

## Repository Structure

```text
pos-mdc-infra/
├── ansible/                          # Ansible playbooks for VM configuration
│   ├── prod/
│   │   └── setup-ssl.yml             # SSL setup for production domains (SAN cert)
│   ├── secrets.yml                   # Ansible Vault encrypted secrets
│   ├── setup-docker.yml              # Docker setup for staging VM
│   ├── setup-docker-prod.yml         # Docker setup for production VM
│   └── setup-ssl.yml                 # SSL setup for staging domains
│
├── modules/                          # Reusable infrastructure templates
│   ├── cloudrun/                     # Cloud Run module
│   ├── compute/                      # Compute Engine (VM) module
│   └── network/                      # VPC and networking module
│
└── environments/                     # Executable environment configurations
    ├── staging/                      # Staging environment
    │   ├── backend.tf
    │   ├── cicd.tf                   # Workload Identity Federation
    │   ├── directus.tf               # Cloud Run Directus + NEG + Backend
    │   ├── frontend.tf               # Cloud Run Frontend + NEG + Backend
    │   ├── main.tf                   # VM, bucket, firewall, ansible trigger
    │   ├── outputs.tf
    │   ├── provider.tf
    │   ├── terraform.tfvars
    │   └── variables.tf
    │
    ├── production/                   # Production environment
    │   ├── backend.tf
    │   ├── directus.tf               # Cloud Run Directus + NEG + Backend
    │   ├── frontend.tf               # Cloud Run Frontend NEG + Backend
    │   ├── main.tf                   # VM, bucket, firewall, ansible trigger
    │   ├── outputs.tf
    │   ├── provider.tf
    │   ├── terraform.tfvars          # ⚠️ Di-gitignore, tidak masuk repo
    │   └── variables.tf
    │
    └── shared/                       # Shared infrastructure (Load Balancer)
        ├── backend.tf
        ├── loadbalancer.tf           # Shared LB, URL map, SSL, forwarding rules
        ├── provider.tf
        ├── terraform.tfvars          # ⚠️ Di-gitignore, tidak masuk repo
        └── variables.tf
```

---

## Architecture

```
User
  ↓
Cloudflare (WAF + SSL Proxy) 🟠
  ↓
GCP Shared Load Balancer (1 IP)
  ├── pos-os-stg-v2.north-star.app          → Cloud Run: directus-staging
  ├── mdc-stg.north-star.app                → Cloud Run: mdc-qios-fe-stg
  ├── pos-os-v2.north-star.app              → Cloud Run: directus-production
  ├── mdc-green-lake-city-v2.north-star.app → Cloud Run: mdc-qios-fe-prod-greenlake
  └── mdc-bintaro-v2.north-star.app         → Cloud Run: mdc-qios-fe-prod-bintaro
```

### SSL Flow
```
Certbot (VM Staging)
  ├── generate cert staging  → upload ke pos-mdc-certs-stg  → attach ke shared-https-proxy
  └── generate cert prod     → upload ke pos-mdc-certs-prod → attach ke shared-https-proxy
```

---

## Responsibility Matrix

| Resource | Managed By |
|---|---|
| Cloud Run Directus (stg & prod) | Terraform |
| Cloud Run Frontend (stg) | Terraform |
| Cloud Run Frontend (prod: bintaro, greenlake) | GitHub Actions CI/CD |
| Artifact Registry | Terraform |
| VM, Firewall, Bucket, IAM | Terraform |
| NEG + Backend Service | Terraform |
| Shared Load Balancer + URL Map | Terraform (`shared/`) |
| SSL Certificates | Ansible (Let's Encrypt via Certbot) |
| Container image releases | GitHub Actions CI/CD |

---

## Key Features

### 1. Modular Design
Infrastructure is composed of reusable modules, simplifying maintenance and enabling rapid provisioning of new environments.

### 2. Shared Load Balancer
A single Classic Application Load Balancer with 1 IP handles all domains across staging and production using host-based routing. This minimizes cost and simplifies DNS management.

### 3. Automated SSL Management
Let's Encrypt certificates are generated and rotated automatically via Ansible Certbot with Cloudflare DNS challenge. Certificates are backed up to GCS buckets per environment.

### 4. Workload Identity Federation (WIF)
Implements secure, keyless authentication for GitHub Actions — no long-lived Service Account keys stored in GitHub Secrets.

### 5. Remote State Protection
Terraform state is stored in GCS (`pos-mdc-tfstate`) per environment:
- `terraform/staging/state`
- `terraform/prod/state`
- `terraform/shared/state`

### 6. Sensitive Variables
All secrets (DB password, admin token, API keys) are stored in `terraform.tfvars` which is gitignored and never committed to the repository.

---

## Prerequisites

### Required Tools

* **Terraform** (v1.5 or later) — https://developer.hashicorp.com/terraform/downloads
* **Google Cloud CLI (`gcloud`)** — https://cloud.google.com/sdk/docs/install
* **Ansible** — https://docs.ansible.com/ansible/latest/installation_guide/index.html

### Required Permissions

* Project Editor or Owner (initial setup)
* IAM Admin, Service Account Admin, Storage Admin

---

## Getting Started

### 1. Authenticate with Google Cloud

```bash
gcloud auth application-default login
gcloud config set project pos-mdc
```

### 2. Apply in Order

⚠️ **Urutan apply penting** — `shared/` bergantung pada backend service dari staging dan production.

```bash
# Step 1: Staging
cd environments/staging
terraform init && terraform apply

# Step 2: Production
cd environments/production
terraform init && terraform apply

# Step 3: Shared (Load Balancer)
cd environments/shared
terraform init && terraform apply
```

### 3. Update DNS Cloudflare

Setelah `shared/` apply, arahkan semua A-Record ke IP dari output `shared_lb_ip`:

```bash
terraform output shared_lb_ip
```

Domain yang perlu diupdate:
- `pos-os-stg-v2.north-star.app`
- `mdc-stg.north-star.app`
- `pos-os-v2.north-star.app`
- `mdc-green-lake-city-v2.north-star.app`
- `mdc-bintaro-v2.north-star.app`

### 4. Generate SSL Certificate

Setelah DNS propagate, jalankan ansible untuk generate cert:

```bash
# Staging
ansible-playbook -i "vm-pos-mdc-stg," -u ubuntu \
  --ssh-common-args='-o ProxyCommand="gcloud compute start-iap-tunnel vm-pos-mdc-stg 22 --listen-on-stdin --project=pos-mdc --zone=asia-southeast2-a"' \
  ansible/setup-ssl.yml \
  --vault-password-file ansible/.vault_pass.txt

# Production
ansible-playbook -i "vm-pos-mdc-stg," -u ubuntu \
  --ssh-common-args='-o ProxyCommand="gcloud compute start-iap-tunnel vm-pos-mdc-stg 22 --listen-on-stdin --project=pos-mdc --zone=asia-southeast2-a"' \
  ansible/prod/setup-ssl.yml \
  --vault-password-file ansible/.vault_pass.txt
```

---

## Adding a New Domain

Jika ada penambahan atau perubahan domain:

1. **Update `shared/loadbalancer.tf`** — tambah `host_rule` dan `path_matcher`
2. **Update `ansible/setup-ssl.yml` atau `ansible/prod/setup-ssl.yml`** — tambah domain ke `domain_name` atau `domain_list`
3. **Update DNS Cloudflare** — arahkan A-Record domain baru ke IP shared LB
4. Apply dan jalankan ansible:

```bash
cd environments/shared && terraform apply
# lalu jalankan ansible sesuai environment
```

---

## Managing CI/CD Access (Workload Identity Federation)

Untuk mengizinkan GitHub repository baru melakukan deploy:

1. Tambahkan repository ke `allowed_github_repos` di `environments/staging/terraform.tfvars`:

```hcl
allowed_github_repos = [
  "northstar-app/mdc-kiosk-fe",
  "northstar-app/new-repo"  # tambah di sini
]
```

2. Apply:

```bash
cd environments/staging && terraform apply
```

---

## Terraform State Management

| Environment | Bucket | Prefix |
|---|---|---|
| Staging | `pos-mdc-tfstate` | `terraform/staging/state` |
| Production | `pos-mdc-tfstate` | `terraform/prod/state` |
| Shared | `pos-mdc-tfstate` | `terraform/shared/state` |

---

## Best Practices

* Selalu `terraform plan` sebelum `terraform apply`.
* Jangan commit `terraform.tfvars` — sudah di-gitignore.
* Apply selalu dengan urutan: staging → production → shared.
* Perubahan domain harus update 3 tempat sekaligus: loadbalancer.tf, ansible, Cloudflare DNS.
* Gunakan pull request dan peer review untuk semua perubahan infrastruktur.
* CI/CD pipeline **tidak boleh** overwrite env vars yang di-manage Terraform.

---

## Maintainer

**Lazwardi Rizki Assidiq**
System Engineer | DevSecOps

---

## License

This project is intended for internal organizational use.
