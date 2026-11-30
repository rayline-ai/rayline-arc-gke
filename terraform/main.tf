provider "google" {
  project = var.project_id
}

data "google_client_config" "default" {}

provider "kubernetes" {
  host                   = "https://${local.cluster_endpoint}"
  token                  = data.google_client_config.default.access_token
  cluster_ca_certificate = local.cluster_ca
}

provider "helm" {
  kubernetes {
    host                   = "https://${local.cluster_endpoint}"
    token                  = data.google_client_config.default.access_token
    cluster_ca_certificate = local.cluster_ca
  }
}

resource "kubernetes_namespace" "app" {
  metadata {
    name = var.namespace
  }
  # Wait for the node pools so the install does not race a cluster without nodes.
  depends_on = [google_container_node_pool.cpu, google_container_node_pool.gpu]
}

# Only when the installer passes the key to Terraform; otherwise they create the
# Secret themselves (see INSTALL-GKE.md) and the key stays out of Terraform state.
resource "kubernetes_secret" "openrouter" {
  count = var.upstream == "openrouter" && var.openrouter_api_key != "" ? 1 : 0
  metadata {
    name      = var.openrouter_secret_name
    namespace = kubernetes_namespace.app.metadata[0].name
  }
  data = {
    "api-key" = var.openrouter_api_key
  }
}
