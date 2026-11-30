locals {
  # The GPU the pool carries: the policy pod's ARC_GPU (which host goldens it replays) and
  # the GKE accelerator label it selects. The chart refuses a mismatch at render.
  gpu = {
    "nvidia-rtx-pro-6000" = { arc_gpu = "RTX-PRO-6000", machine_family = "g4-", disk_type = "hyperdisk-balanced" }
    "nvidia-l4"           = { arc_gpu = "L4", machine_family = "g2-", disk_type = "pd-balanced" }
  }[var.gpu_accelerator_type]

  # Everything Terraform decides. values-marketplace.yaml holds the static
  # marketplace settings; this is merged over it.
  app_values = {
    upstream = var.upstream
    images = {
      agentgateway = "${var.agentgateway_image_repo}:${var.agentgateway_image_tag}"
      envoy        = "${var.envoy_image_repo}:${var.envoy_image_tag}"
      vsr          = "${var.arc_cell_image_repo}:${var.arc_cell_image_tag}"
      redis        = "${var.redis_image_repo}:${var.redis_image_tag}"
      python       = "${var.python_image_repo}:${var.python_image_tag}"
    }
    policy = {
      image       = "${var.arc_policy_image_repo}:${var.arc_policy_image_tag}"
      bundleImage = "${var.arc_policy_bundle_image_repo}:${var.arc_policy_bundle_image_tag}"
      env         = { ARC_GPU = local.gpu.arc_gpu }
      nodeSelector = {
        "cloud.google.com/gke-accelerator" = var.gpu_accelerator_type
      }
    }
    marketplace = {
      serviceName        = var.marketplace_service_name
      partnerSolutionURN = var.marketplace_partner_solution_urn
    }
    openrouter = {
      secretName = var.openrouter_secret_name
    }
    agentgateway = {
      apiKeys = [for k in var.edge_api_keys : {
        keyHash  = "sha256:${k.key_sha256}"
        metadata = { name = k.name, user = k.name }
        budgets = [{
          name             = "daily-usd"
          limit            = { unit = "USD", amount = k.daily_usd_budget }
          window           = { rolling = "24h" }
          onBudgetExceeded = "Block"
        }]
      }]
      service = {
        type = var.edge_service_type
        annotations = var.edge_service_type == "LoadBalancer" && var.edge_internal_load_balancer ? {
          "networking.gke.io/load-balancer-type" = "Internal"
        } : {}
      }
    }
  }
}

resource "helm_release" "app" {
  name      = var.helm_release_name
  namespace = kubernetes_namespace.app.metadata[0].name

  repository = var.helm_chart_repo
  chart      = var.helm_chart_name
  version    = var.helm_chart_version

  values = local.release_values

  # The policy pod needs a GPU node (autoscaler scale-up), an image pull of
  # ~9 GB and up to 15 min to load the package; do not block the apply on it.
  wait    = false
  timeout = 900

  # With Vertex, the cell's first calls need the API on and its role granted.
  depends_on = [kubernetes_secret.openrouter, google_project_iam_member.vertex_user]
}
