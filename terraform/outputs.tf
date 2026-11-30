output "cluster_name" {
  value = var.cluster_name
}

output "cluster_location" {
  value = var.cluster_location
}

output "namespace" {
  value = var.namespace
}

output "edge_service" {
  description = "In-cluster address of the API edge (Anthropic Messages, OpenAI Responses and Chat Completions)."
  value       = "http://${var.helm_release_name}-edge.${var.namespace}.svc.cluster.local:4000"
}

output "connect_command" {
  description = "Reach the edge from your machine."
  value       = "gcloud container clusters get-credentials ${var.cluster_name} --location=${var.cluster_location} --project=${var.project_id} && kubectl -n ${var.namespace} port-forward svc/${var.helm_release_name}-edge 4000:4000"
}

output "readiness_command" {
  description = "The policy pod takes up to ~15 min after its GPU node starts; the cell is ready after it."
  value       = "kubectl -n ${var.namespace} get pods -l app.kubernetes.io/instance=${var.helm_release_name} -w"
}
