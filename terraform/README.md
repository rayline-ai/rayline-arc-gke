# Rayline ARC router on GKE

Installs the Rayline ARC router (Helm chart `rayline-arc`) on a new or existing
GKE Standard cluster, with a GPU node pool (one NVIDIA RTX PRO 6000 or L4 per node) for
the ARC policy service.

## Usage

```hcl
module "rayline_arc" {
  source           = "./"
  project_id       = "my-project"
  cluster_name     = "rayline-arc"
  cluster_location = "us-central1-b"
  create_cluster   = true
  gpu_zones        = ["us-central1-a", "us-central1-b", "us-central1-c"] # zones with L4 (check-zones.sh)
  edge_api_keys    = [{ name = "team-a", key_sha256 = "<sha256 hex of the key>", daily_usd_budget = 50 }]
}
```

By default (`upstream = "vertex"`) the router calls models on Vertex AI in
`vertex_project` (default: `project_id`) as its own Kubernetes identity through
Workload Identity: the module enables `aiplatform.googleapis.com` and grants that
identity `roles/aiplatform.user`. No key. Before the first request, accept the
partner model terms in Vertex AI Model Garden for Claude Haiku, Sonnet and Opus
5.5, Grok 4.7 and DeepSeek V4.1 Flash (Terraform cannot).

OpenRouter is an opt-in: set `upstream = "openrouter"` and create the provider
key Secret before applying (or pass `openrouter_api_key`, which then lives in
Terraform state):

```sh
kubectl create namespace rayline-arc
kubectl -n rayline-arc create secret generic openrouter-api-key --from-file=api-key=./openrouter.key
```

The full guide is USER-GUIDE.md in this repository.

## Requirements

- Terraform >= 1.5.7; providers google >= 5.40, helm 2.x, kubernetes 2.x.
- APIs: container.googleapis.com, compute.googleapis.com; with `upstream = "vertex"`
  the module enables aiplatform.googleapis.com.
- With `upstream = "vertex"`, the deploying identity needs to grant
  `roles/aiplatform.user` on `vertex_project` (Project IAM Admin there).
- With `upstream = "vertex"` (the default), the `arc_cell_image_*` the listing
  publishes must be a Vertex-capable cell image (the `google-access-token` provider
  and the Vertex request and response adapters, which decode Grok 4.7 and DeepSeek V4.1
  Flash responses); the listing's own arc-cell image is.
- With `upstream = "vertex"` and an existing cluster (`create_cluster = false`):
  Workload Identity on (`<project_id>.svc.id.goog`) and `GKE_METADATA` on its node
  pools. The plan stops if the cluster has no workload pool; the node pool setting is
  not checked.
- GPU quota in the region (on-demand or preemptible) for the chosen GPU: NVIDIA RTX PRO 6000
  (`gpu_accelerator_type = "nvidia-rtx-pro-6000"`, `gpu_machine_type` a g4 type) or NVIDIA L4
  (`gpu_accelerator_type = "nvidia-l4"`, `gpu_machine_type = "g2-standard-16"` or `g2-standard-32`;
  the default, as declared in the Marketplace listing).
