# upstream = "vertex" (the default): the cell calls Vertex AI in vertex_project as its own
# Kubernetes service account through Workload Identity. No Google service account and no key:
# the Vertex AI API and one role binding for that principal. Same shape as deploy/vertex.tf.

data "google_project" "cluster" {
  count      = var.upstream == "vertex" ? 1 : 0
  project_id = var.project_id
}

locals {
  vertex_project = var.vertex_project != "" ? var.vertex_project : var.project_id

  # The chart's default vertex.models cards. Helm merges maps, so a card vertex_models leaves
  # out is passed as null (removed) and the chart disables it. The chart comes from an OCI
  # repository here, so the list is kept in step with chart/values.yaml by ci/check.sh.
  chart_vertex_cards = [
    "claude-haiku-5.5",
    "claude-sonnet-5.5",
    "claude-opus-5.5",
    "grok-4.7",
    "deepseek-v4.1-flash",
    "deepseek-v4.1-flash-1017",
  ]
  vertex_models = merge({ for card in local.chart_vertex_cards : card => null }, var.vertex_models)

  # The pool is always the cluster's project; the binding is on vertex_project.
  vertex_principal = var.upstream == "vertex" ? join("/", [
    "principal://iam.googleapis.com/projects/${data.google_project.cluster[0].number}",
    "locations/global/workloadIdentityPools/${var.project_id}.svc.id.goog",
    # The chart's <fullname>-cell: the release name cut to 50 characters, no trailing "-".
    "subject/ns/${var.namespace}/sa/${trimsuffix(substr(var.helm_release_name, 0, 50), "-")}-cell",
  ]) : ""

  # The second values document helm.tf passes with upstream = vertex.
  vertex_values = {
    vertex = {
      project  = local.vertex_project
      location = var.vertex_location
      models   = local.vertex_models
    }
  }

  # helm_release.app's values (ci/check.sh renders exactly these): the static overlay, what
  # Terraform decides, and the vertex block only with upstream = vertex.
  release_values = concat(
    [
      file("${path.module}/values-marketplace.yaml"),
      yamlencode(local.app_values),
    ],
    var.upstream == "vertex" ? [yamlencode(local.vertex_values)] : [],
  )
}

# Left enabled on destroy: other things in the project may use it.
resource "google_project_service" "aiplatform" {
  count              = var.upstream == "vertex" ? 1 : 0
  project            = local.vertex_project
  service            = "aiplatform.googleapis.com"
  disable_on_destroy = false
}

resource "google_project_iam_member" "vertex_user" {
  count   = var.upstream == "vertex" ? 1 : 0
  project = local.vertex_project
  role    = "roles/aiplatform.user"
  member  = local.vertex_principal
  # A new cluster creates the <project>.svc.id.goog pool the member names; IAM refuses the
  # member before it exists.
  depends_on = [google_project_service.aiplatform, google_container_cluster.app]

  lifecycle {
    # An existing cluster without Workload Identity would run the cell as the node's service
    # account, and every Vertex AI call would fail with 403.
    precondition {
      condition     = var.create_cluster || try(data.google_container_cluster.existing[0].workload_identity_config[0].workload_pool, "") == "${var.project_id}.svc.id.goog"
      error_message = "upstream = vertex needs Workload Identity (workload pool ${var.project_id}.svc.id.goog) on the existing cluster ${var.cluster_name}, with GKE_METADATA on its node pools. Enable it, or set upstream = \"openrouter\"."
    }
  }
}
