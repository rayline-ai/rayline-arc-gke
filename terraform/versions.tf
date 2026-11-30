# Infrastructure Manager (which runs Marketplace Terraform deployments) defaults to
# Terraform 1.5.7, so nothing here needs a newer core.
terraform {
  required_version = ">= 1.5.7"
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 5.40.0, < 8.0.0"
    }
    # 2.x keeps the `set` block syntax of Google's starter module.
    helm = {
      source  = "hashicorp/helm"
      version = ">= 2.8.0, < 3.0.0"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = ">= 2.20.0, < 3.0.0"
    }
  }
}
