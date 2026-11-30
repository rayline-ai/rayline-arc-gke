# Rayline ARC Router for Google Kubernetes Engine

Rayline ARC Router runs in your own Google Cloud project. It routes each turn of a coding agent
(Claude Code, Codex, and other clients of the Anthropic Messages or OpenAI APIs) to a model on Vertex
AI. A small policy model on one GPU in your cluster makes the routing decision.

Install it from its Google Cloud Marketplace listing. This repository holds the deployment
configuration that the listing uses.

| Path | What |
|---|---|
| [`terraform/`](terraform/) | The Terraform module that Marketplace deploys: GKE cluster (optional), CPU and GPU node pools, Vertex AI access through Workload Identity, and the router release |
| [`USER-GUIDE.md`](USER-GUIDE.md) | Prerequisites, deployment, first use with Claude Code and Codex, upgrade, delete, troubleshooting |
| [`NOTICE.md`](NOTICE.md) | Third-party components in the container images |
| [`LICENSE`](LICENSE) | Apache License 2.0, for the files in this repository |

Pricing: $1.00 per GPU-hour while the routing policy holds a GPU, billed through Google Cloud
Marketplace. Google bills the GKE infrastructure and Vertex AI model usage to your project separately.

Terms: Google Cloud Marketplace's standard end-user licence agreement, shown on the listing.
Support: email help@rayline.ai, business hours.

The Terraform files in this repository are licensed under the [Apache License 2.0](LICENSE). The
router software and its container images are licensed under the listing's end-user licence agreement.
