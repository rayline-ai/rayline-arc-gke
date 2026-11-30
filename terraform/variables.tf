# --- Set by Marketplace at deploy time (do not put these in marketplace_test.tfvars) ---

variable "project_id" {
  type        = string
  description = "Project to install into."
}

variable "helm_chart_repo" {
  type        = string
  description = "OCI repository of the chart. Marketplace replaces it with its own copy."
  default     = "oci://us-docker.pkg.dev/rayline-sh-public/arc"
}

variable "helm_chart_name" {
  type    = string
  default = "rayline-arc"
}

variable "helm_chart_version" {
  type        = string
  description = "Chart version (the OCI tag helm pulls). Marketplace sets it to its copy's version."
  default     = "1.0.0"
}

# Image variables: schema.yaml maps each to a part of the image URI; Marketplace
# fills them with its copies at publish time. Defaults are for local testing.

variable "agentgateway_image_repo" {
  type    = string
  default = "us-docker.pkg.dev/rayline-sh-public/arc/rayline-arc/agentgateway"
}
variable "agentgateway_image_tag" {
  type    = string
  default = "1.0"
}
variable "envoy_image_repo" {
  type    = string
  default = "us-docker.pkg.dev/rayline-sh-public/arc/rayline-arc/envoy"
}
variable "envoy_image_tag" {
  type    = string
  default = "1.0"
}
variable "arc_cell_image_repo" {
  type    = string
  default = "us-docker.pkg.dev/rayline-sh-public/arc/rayline-arc/arc-cell"
}
variable "arc_cell_image_tag" {
  type    = string
  default = "1.0"
}
variable "redis_image_repo" {
  type    = string
  default = "us-docker.pkg.dev/rayline-sh-public/arc/rayline-arc/redis"
}
variable "redis_image_tag" {
  type    = string
  default = "1.0"
}
variable "python_image_repo" {
  type    = string
  default = "us-docker.pkg.dev/rayline-sh-public/arc/rayline-arc/python"
}
variable "python_image_tag" {
  type    = string
  default = "1.0"
}
variable "arc_policy_image_repo" {
  type    = string
  default = "us-docker.pkg.dev/rayline-sh-public/arc/rayline-arc/arc-policy"
}
variable "arc_policy_image_tag" {
  type    = string
  default = "1.0"
}
variable "arc_policy_bundle_image_repo" {
  type    = string
  default = "us-docker.pkg.dev/rayline-sh-public/arc/rayline-arc/arc-policy-bundle"
}
variable "arc_policy_bundle_image_tag" {
  type    = string
  default = "1.0"
}

# Fixed per product (from Producer Portal); set by us before packaging, not by customers.

variable "marketplace_service_name" {
  type        = string
  description = "Producer Portal service name; puts the usage-billing annotation on the GPU policy pod. Empty: no billing annotation."
  default     = "rayline-arc-router.endpoints.rayline-sh-public.cloud.goog"
}

variable "marketplace_partner_solution_urn" {
  type        = string
  description = "Producer Portal consumption-tracking label value (goog-partner-solution). Empty: no label."
  default     = "isol_plb32_001kf00001hpngsiar_6vuwg6p5lncfpnra32vaszbydblg7rpr"
}

# --- Cluster ---

variable "create_cluster" {
  type        = bool
  description = "Create a new GKE Standard cluster. False: install into the existing cluster cluster_name."
  default     = false
}

variable "cluster_name" {
  type        = string
  description = "GKE cluster to create or use."
}

variable "cluster_location" {
  type        = string
  description = "Zone (e.g. us-central1-b) or region of the cluster."
}

variable "release_channel" {
  type        = string
  description = "GKE release channel for a new cluster."
  default     = "REGULAR"
}

variable "network_name" {
  type    = string
  default = "default"
}

variable "subnetwork_name" {
  type    = string
  default = "default"
}

variable "node_service_account" {
  type        = string
  description = "Service account for new node pools. Empty: the Compute Engine default service account."
  default     = ""
}

variable "cpu_machine_type" {
  type    = string
  default = "e2-standard-4"
}

variable "cpu_node_count" {
  type        = number
  description = "CPU nodes per zone in the new cluster."
  default     = 2
}

# --- GPU node pool for the ARC policy service ---

variable "create_gpu_pool" {
  type        = bool
  description = "Create the GPU node pool (in the new or the existing cluster)."
  default     = true
}

variable "gpu_pool_name" {
  type    = string
  default = "arc-policy-gpu"
}

variable "gpu_machine_type" {
  type        = string
  description = "One GPU per node. RTX PRO 6000: g4-standard-48. L4: g2-standard-16 or g2-standard-32."
  default     = "g2-standard-16"
  validation {
    condition     = contains(["g4-standard-48", "g2-standard-16", "g2-standard-32"], var.gpu_machine_type)
    error_message = "gpu_machine_type must be g4-standard-48 for RTX PRO 6000 (g4-standard-96, -192 and -384 carry 2, 4 and 8 GPUs; the policy pod uses one), or g2-standard-16 or g2-standard-32 for L4: smaller shapes cannot hold the policy pod, and other GPUs are not supported by this release."
  }
}

variable "gpu_accelerator_type" {
  type        = string
  description = "nvidia-rtx-pro-6000 (g4 machine types) or nvidia-l4 (g2 machine types). The policy package carries goldens for both."
  default     = "nvidia-l4"
  validation {
    condition     = contains(["nvidia-rtx-pro-6000", "nvidia-l4"], var.gpu_accelerator_type)
    error_message = "gpu_accelerator_type must be nvidia-rtx-pro-6000 or nvidia-l4: on A10G, A100 and other GPUs the policy engine differs from the qualified one."
  }
}

variable "gpu_accelerator_count" {
  type        = number
  description = "GPUs per node. Always 1: every allowed machine type carries one GPU, and the policy pod uses one."
  default     = 1
  validation {
    condition     = var.gpu_accelerator_count == 1
    error_message = "gpu_accelerator_count must be 1: the allowed machine types (g4-standard-48, g2-standard-16, g2-standard-32) carry one GPU each."
  }
}

variable "gpu_spot" {
  type        = bool
  description = "Use Spot VMs (cheaper, can be preempted or stocked out; uses the preemptible GPU quota)."
  default     = false
}

variable "gpu_zones" {
  type        = list(string)
  description = "Zones for the GPU pool, each offering the machine type. Empty: the cluster's zone(s)."
  default     = []
}

variable "gpu_driver_version" {
  type        = string
  description = "GKE-managed driver: LATEST (R580+ on current GKE, required by the CUDA 13 policy image), DEFAULT or INSTALLATION_DISABLED."
  default     = "LATEST"
  validation {
    condition     = contains(["LATEST", "DEFAULT", "INSTALLATION_DISABLED"], var.gpu_driver_version)
    error_message = "gpu_driver_version must be LATEST, DEFAULT or INSTALLATION_DISABLED."
  }
}

variable "gpu_min_nodes" {
  type        = number
  description = "Minimum GPU nodes in total. 0 lets the autoscaler remove the node when no policy pod runs."
  default     = 0
}

variable "gpu_max_nodes" {
  type    = number
  default = 1
}

variable "gpu_disk_type" {
  type        = string
  description = "Boot disk type for the GPU nodes. Empty: the machine family's own (g4 boots from Hyperdisk only: hyperdisk-balanced; g2 does not take Hyperdisk Balanced: pd-balanced)."
  default     = ""
}

variable "gpu_disk_size_gb" {
  type    = number
  default = 200
}

# --- Application ---

variable "helm_release_name" {
  type    = string
  default = "rayline-arc"
}

variable "namespace" {
  type    = string
  default = "rayline-arc"
}

# --- LLM upstream ---

variable "upstream" {
  type        = string
  description = "Where the router sends model calls: vertex (Vertex AI in vertex_project, as the router's own Google identity through Workload Identity; no keys) or openrouter (opt-in; needs your OpenRouter key)."
  default     = "vertex"
  validation {
    condition     = contains(["vertex", "openrouter"], var.upstream)
    error_message = "upstream must be vertex or openrouter."
  }
}

variable "vertex_project" {
  type        = string
  description = "upstream = vertex: the project whose Vertex AI the router calls (model usage is billed there). Empty: project_id."
  default     = ""
}

variable "vertex_location" {
  type        = string
  description = "upstream = vertex: the Vertex AI endpoint. Only global: Claude 5.5 is not served on single-region endpoints, and on the us/eu multi-regions DeepSeek V4.1 Flash (and on eu Grok 4.7) is not."
  default     = "global"
  validation {
    condition     = var.vertex_location == "global"
    error_message = "vertex_location must be global for this release."
  }
}

variable "vertex_models" {
  type        = map(string)
  description = "upstream = vertex: model card -> the id Vertex AI serves it as. Remove a card to exclude that model; the router then chooses among the rest."
  default = {
    "claude-haiku-5.5"         = "claude-haiku-5-5"
    "claude-sonnet-5.5"        = "claude-sonnet-5-5"
    "claude-opus-5.5"          = "claude-opus-5-5"
    "grok-4.7"                 = "xai/grok-4.7"
    "deepseek-v4.1-flash"      = "deepseek-ai/deepseek-v4.1-flash-maas"
    "deepseek-v4.1-flash-1017" = "deepseek-ai/deepseek-v4.1-flash-maas"
  }
  validation {
    condition     = length(var.vertex_models) > 0
    error_message = "vertex_models must keep at least one model."
  }
}

variable "openrouter_secret_name" {
  type        = string
  description = "upstream = openrouter: Kubernetes Secret (key api-key) holding the OpenRouter key in the namespace."
  default     = "openrouter-api-key"
}

variable "openrouter_api_key" {
  type        = string
  description = "upstream = openrouter: your OpenRouter API key. Set: Terraform creates the Secret (the key is then in Terraform state). Empty: create the Secret yourself before installing. Ignored with upstream = vertex."
  default     = ""
  sensitive   = true
}

variable "edge_api_keys" {
  type = list(object({
    name             = string
    key_sha256       = string
    daily_usd_budget = number
  }))
  description = "Client API keys accepted by the edge: name, sha256 hex of the raw key (never the raw key), daily USD budget. Empty refuses every request until keys are added."
  default     = []
  validation {
    condition     = alltrue([for k in var.edge_api_keys : can(regex("^[0-9a-f]{64}$", k.key_sha256))])
    error_message = "key_sha256 must be 64 lowercase hex characters (sha256 of the raw key)."
  }
}

variable "edge_service_type" {
  type        = string
  description = "ClusterIP (reach it with kubectl port-forward) or LoadBalancer."
  default     = "ClusterIP"
}

variable "edge_internal_load_balancer" {
  type        = bool
  description = "With LoadBalancer: an internal (VPC-only) load balancer. The edge serves plain HTTP; keep it internal unless TLS is added in front."
  default     = true
}
