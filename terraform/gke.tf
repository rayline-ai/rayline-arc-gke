locals {
  # "us-central1-b" is a zone, "us-central1" a region.
  cluster_is_zonal = length(split("-", var.cluster_location)) > 2
  cluster_region   = local.cluster_is_zonal ? join("-", slice(split("-", var.cluster_location), 0, 2)) : var.cluster_location

  cluster_endpoint = var.create_cluster ? google_container_cluster.app[0].endpoint : data.google_container_cluster.existing[0].endpoint
  cluster_ca = base64decode(var.create_cluster
    ? google_container_cluster.app[0].master_auth[0].cluster_ca_certificate
  : data.google_container_cluster.existing[0].master_auth[0].cluster_ca_certificate)
  cluster_id = var.create_cluster ? google_container_cluster.app[0].id : data.google_container_cluster.existing[0].id

  node_service_account = var.node_service_account != "" ? var.node_service_account : null
  gpu_zones            = length(var.gpu_zones) > 0 ? var.gpu_zones : (local.cluster_is_zonal ? [var.cluster_location] : null)
}

data "google_container_cluster" "existing" {
  count    = var.create_cluster ? 0 : 1
  name     = var.cluster_name
  location = var.cluster_location
}

# GKE Standard with Dataplane V2 (enforces the chart's NetworkPolicies) and
# Workload Identity.
resource "google_container_cluster" "app" {
  count    = var.create_cluster ? 1 : 0
  name     = var.cluster_name
  location = var.cluster_location

  network    = var.network_name
  subnetwork = var.subnetwork_name

  remove_default_node_pool = true
  initial_node_count       = 1
  deletion_protection      = false

  datapath_provider = "ADVANCED_DATAPATH"
  release_channel {
    channel = var.release_channel
  }
  workload_identity_config {
    workload_pool = "${var.project_id}.svc.id.goog"
  }
}

resource "google_container_node_pool" "cpu" {
  count      = var.create_cluster ? 1 : 0
  name       = "cpu-pool"
  cluster    = google_container_cluster.app[0].id
  location   = var.cluster_location
  node_count = var.cpu_node_count

  node_config {
    machine_type    = var.cpu_machine_type
    disk_size_gb    = 50
    service_account = local.node_service_account
    oauth_scopes    = ["https://www.googleapis.com/auth/cloud-platform"]
    workload_metadata_config {
      mode = "GKE_METADATA"
    }
  }
}

# One GPU per node for the ARC policy service: RTX PRO 6000 on g4, or L4 on g2. Autoscales from
# gpu_min_nodes (default 0): a GPU node exists only while a policy pod is scheduled.
resource "google_container_node_pool" "gpu" {
  count          = var.create_gpu_pool ? 1 : 0
  name           = var.gpu_pool_name
  cluster        = local.cluster_id
  location       = var.cluster_location
  node_locations = local.gpu_zones

  initial_node_count = var.gpu_min_nodes
  autoscaling {
    total_min_node_count = var.gpu_min_nodes
    total_max_node_count = var.gpu_max_nodes
    # Take capacity in whichever zone has it (Spot G4 stocks out per zone).
    location_policy = "ANY"
  }

  node_config {
    machine_type    = var.gpu_machine_type
    spot            = var.gpu_spot
    disk_type       = var.gpu_disk_type != "" ? var.gpu_disk_type : local.gpu.disk_type
    disk_size_gb    = var.gpu_disk_size_gb
    service_account = local.node_service_account
    oauth_scopes    = ["https://www.googleapis.com/auth/cloud-platform"]

    guest_accelerator {
      type  = var.gpu_accelerator_type
      count = var.gpu_accelerator_count
      gpu_driver_installation_config {
        gpu_driver_version = var.gpu_driver_version
      }
    }

    # The chart's policy pod selects cloud.google.com/gke-accelerator (set by GKE)
    # and tolerates this taint; nothing else lands on the GPU node.
    taint {
      key    = "nvidia.com/gpu"
      value  = "present"
      effect = "NO_SCHEDULE"
    }

    workload_metadata_config {
      mode = "GKE_METADATA"
    }
  }

  lifecycle {
    ignore_changes = [initial_node_count]
    precondition {
      condition     = startswith(var.gpu_machine_type, local.gpu.machine_family)
      error_message = "gpu_machine_type ${var.gpu_machine_type} does not carry ${var.gpu_accelerator_type}: use a ${local.gpu.machine_family}standard shape."
    }
  }
}
