# Rayline ARC Router on Google Cloud Marketplace: user guide

Rayline ARC Router runs in your own Google Cloud project. Your coding agents (Claude Code, Codex, and
other clients of the Anthropic Messages or OpenAI APIs) send each turn to the router. A small policy
model on one GPU in your cluster then chooses which model on Vertex AI answers that turn.

## What gets installed

| Component | What it does | Runs on |
|---|---|---|
| **edge** (agentgateway) | Serves the Anthropic Messages, OpenAI Responses and Chat Completions APIs on port 4000. Checks your client API keys and enforces each key's daily USD budget. | CPU node |
| **cell** (Envoy and router) | Asks the policy which model to use, then calls that model on Vertex AI. | CPU node |
| **policy** | The routing policy model (ARC-1.0). At start it checks itself against recorded answers for your GPU type. | 1 GPU node |
| **valkey** | Session state and usage records, on a persistent volume. | CPU node |

The deployment can also create the GKE Standard cluster (`create_cluster`), a CPU node pool and a GPU
node pool that scales from 0. Model calls go only from the cell to Vertex AI in your project. Rayline
receives no prompts, responses or usage data, and the router runs no telemetry or licence check.

## Pricing

- **Rayline ARC Router:** $1.00 per GPU-hour while the policy pod holds a GPU, billed through Google
  Cloud Marketplace.
- **Google Cloud, billed to your project at list price:**
  - the GKE cluster fee;
  - the CPU and GPU nodes and their disks;
  - Vertex AI model usage, per token, at the partner models' Vertex AI prices.

The GPU node, and the $1.00 per hour, run whenever the policy pod is scheduled, whether or not
requests arrive. See [Stop paying for an idle GPU](#stop-paying-for-an-idle-gpu).

## 1. Before you deploy

1. **GPU quota.** You need quota for one GPU in the region you deploy to, in IAM & Admin > Quotas:
   - **NVIDIA L4** (the default): `NVIDIA_L4_GPUS`, or `PREEMPTIBLE_NVIDIA_L4_GPUS` with `gpu_spot`. Machine type `g2-standard-16` or `g2-standard-32`.
   - **NVIDIA RTX PRO 6000:** "GPUs per GPU family" (`GPUS-PER-GPU-FAMILY-per-project-region`) with `gpu_family` = `NVIDIA_RTX_PRO_6000`, or `PREEMPTIBLE_NVIDIA_RTX_PRO_6000_GPUS` with `gpu_spot`. Machine type `g4-standard-48`.

   A zone can offer a machine type and still be out of stock. Put two or three zones in `gpu_zones`.
2. **Vertex AI model access.** In the Cloud console, open Vertex AI > Model Garden in the project
   the router will call (`vertex_project`, by default the deployment project). Enable each model you
   want routed: Claude Haiku 5.5, Claude Sonnet 5.5, Claude Opus 5.5, Grok 4.7 and DeepSeek V4.1 Flash.
   Terraform can't accept model terms for you. To leave a model out, remove it from `vertex_models`,
   and the router chooses among the rest.

   Each model has its own **Enable** button. For the Claude models it opens a short access form from
   Anthropic, then a Marketplace agreement (billed per token, nothing upfront). A turn the router sends
   to a model that isn't enabled fails with `404` ("model service returned an invalid error response").
3. **Permissions for the account that deploys.** Two things are needed:
   - Create GKE clusters and node pools in the project.
   - Grant `roles/aiplatform.user` on `vertex_project` to the router's identity. That grant needs Project IAM Admin there.

   The deployment enables `aiplatform.googleapis.com` on `vertex_project`.

   With **Deployment Service Account > New account**, the deploy form creates the service account
   and grants it the six roles the deployment needs: Kubernetes Engine Admin, Service Account User,
   Service Usage Admin, Project IAM Admin, Cloud Infrastructure Manager Agent and Compute Viewer.
   With an existing account, grant it those six roles first.
4. **Client API keys.** Generate one random key per team or user. Keep the raw keys yourself, and
   give the deployment only their SHA-256 hashes:

   ```sh
   KEY=$(openssl rand -hex 32); echo "$KEY" > team-a.key; chmod 600 team-a.key
   printf %s "$KEY" | sha256sum | cut -d' ' -f1   # key_sha256 (hash without the newline); on macOS: shasum -a 256
   ```

## 2. Deploy from Marketplace

On the product page, click the deploy button and fill in the form:
<!-- Wording kept generic: the button label isn't visible from the producer side (2026-11-30). -->

| Field | What to enter |
|---|---|
| Create cluster / Cluster name / Cluster location | A new cluster (zone such as `us-central1-b`, or a region), or the name and location of an existing GKE Standard cluster. An existing cluster needs Workload Identity on (`<project>.svc.id.goog`) and `GKE_METADATA` on its node pools. |
| GPU accelerator type / GPU machine type | `nvidia-l4` with `g2-standard-16` (default) or `g2-standard-32`; or `nvidia-rtx-pro-6000` with `g4-standard-48`. |
| GPU zones | Zones in the cluster's region that offer the machine type. Empty means the cluster's own zone or zones. |
| Spot | Cheaper GPU nodes that can be preempted or be out of stock. Uses the preemptible quota. |
| Client API keys | A list of `{name, key_sha256, daily_usd_budget}`. Each budget counts the model spend of that key's requests over a rolling 24 hours. |
| Edge service type | `ClusterIP` (reach it with `kubectl port-forward`) or `LoadBalancer`. `LoadBalancer` is internal (VPC-only) by default. |
| Vertex project | Leave empty to call Vertex AI in the deployment project. Model usage is billed to the project you name. |

Deploy. Infrastructure Manager applies the Terraform. Its outputs include `connect_command` and
`readiness_command`.

If Deploy fails at once with "Service account ... does not exist" while creating a new account, IAM
hasn't caught up with the account the form just created. Delete that service account (it has no roles
yet), wait two minutes, and deploy again.

## 3. Wait for ready

```sh
kubectl -n rayline-arc get pods -w
```

Start-up has these steps:
- The GPU node scales up from 0: 2 to 5 minutes, longer when the zones are out of stock.
- The policy image pulls: about 9 GB.
- The policy loads its package and checks itself on your GPU type.

Allow 15 minutes. In our L4 test on 2026-11-25 the policy pod was Ready about 7 minutes after its GPU
node was created, 190 s of that after its container started.
Until it is ready, requests get `503` with `x-vsr-failure-class: not_ready`, or `529` with
`policy service is starting` right after it turns ready.

## 4. Smoke test

```sh
# From the deployment's outputs:
gcloud container clusters get-credentials CLUSTER --location=LOCATION --project=PROJECT
kubectl -n rayline-arc port-forward svc/rayline-arc-edge 4000:4000 &

curl -sS -o /dev/null -D - http://127.0.0.1:4000/v1/messages \
  -H "authorization: Bearer $(cat team-a.key)" -H 'content-type: application/json' \
  -H 'anthropic-version: 2023-06-01' \
  -d '{"model":"arc-sage-1.0","max_tokens":32,"messages":[{"role":"user","content":"Say hello in five words."}]}' \
  | grep -iE '^HTTP|^x-vsr-selected-model'
```

A working router answers `HTTP/1.1 200` with `x-vsr-selected-model: <the model it chose>`.

| Answer | Meaning |
|---|---|
| `401` | Wrong or missing key. |
| `400` | The model isn't `arc-1.0`, `arc-swift-1.0` or `arc-sage-1.0`. |
| `503 not_ready` | Still starting. |
| `404`, "model service returned an invalid error response" | The model the router chose isn't enabled in Model Garden (step 1.2). Enable it, or remove it from `vertex_models`. |
| `403` for a few minutes after deploy | The Vertex AI grant is still propagating. Wait up to about 7 minutes. |

## 5. Use it from Claude Code and Codex

The router serves three model ids:
- `arc-sage-1.0`: strong.
- `arc-swift-1.0`: fast.
- `arc-1.0`: the default.

Point your client at one of them.

**Effort instructions in your turns.** For some routing choices the router appends a short effort instruction to the end of your turn, for example "Until the next steering instruction, use minimal deliberation and take the most obvious useful next action promptly. Keep checking tool results and task requirements.", or "Until the next steering instruction, use your normal judgement." It is how the routing policy sets the effort for that turn. It is added when the effort level changes and kept in later turns of the conversation. Only the Claude models get it. A model that shows its thinking may mention the instruction as if you had asked for it.

**Claude Code.** Put the key in `ANTHROPIC_AUTH_TOKEN`, which Claude Code sends as a Bearer token. Don't use `ANTHROPIC_API_KEY`.

```sh
export ANTHROPIC_BASE_URL=http://127.0.0.1:4000
export ANTHROPIC_AUTH_TOKEN=$(cat team-a.key)
export ANTHROPIC_MODEL=arc-sage-1.0 ANTHROPIC_SMALL_FAST_MODEL=arc-swift-1.0
export ANTHROPIC_DEFAULT_OPUS_MODEL=arc-sage-1.0 ANTHROPIC_DEFAULT_SONNET_MODEL=arc-sage-1.0
export ANTHROPIC_DEFAULT_HAIKU_MODEL=arc-swift-1.0 CLAUDE_CODE_SUBAGENT_MODEL=arc-sage-1.0
claude
```

**Codex.** Add this to `~/.codex/config.toml`:

```toml
[model_providers.arc]
name = "Rayline ARC"
base_url = "http://127.0.0.1:4000/v1"
env_key = "ARC_API_KEY"
wire_api = "responses"
```

```sh
ARC_API_KEY=$(cat team-a.key) codex -c model_provider=arc -m arc-sage-1.0
```

**Reach the edge without port-forward.** Set the edge service type to `LoadBalancer` to get an
internal load balancer, reachable only inside your VPC. The edge speaks plain HTTP, so don't
expose it to the internet without TLS in front.

**Add or remove a key.** Change the client API keys in the deployment and apply it again. The edge
picks up the change within about a minute, without a restart.

## Stop paying for an idle GPU

```sh
kubectl -n rayline-arc scale statefulset/rayline-arc-policy --replicas=0   # stop; the GPU node goes in ~10 min
kubectl -n rayline-arc scale statefulset/rayline-arc-policy --replicas=1   # start again; ready in 5-15 min
```

While the policy is scaled to 0, the router answers `503` and the Rayline GPU-hour charge stops. The
CPU nodes and the cluster fee keep running until you delete the deployment.

## Upgrade

New versions are published on the listing. Updating the deployment to the new version replaces
each component in place. The policy pod takes up to 15 minutes to come back, so expect a short
gap. Valkey data and the edge's budget counters are kept on their volumes. Marketplace deploys the module
with Infrastructure Manager, so an update is a new revision of the same Infrastructure Manager deployment;
see Google's [Update a deployment](https://docs.cloud.google.com/infrastructure-manager/docs/update-deployment).

## Delete

Delete the deployment from the console's Solution deployments page, or with
`gcloud infra-manager deployments delete projects/PROJECT_ID/locations/LOCATION/deployments/DEPLOYMENT_ID`
(see Google's [Delete a deployment](https://docs.cloud.google.com/infrastructure-manager/docs/delete-deployments)).
<!-- Solution deployments page for Marketplace Terraform deployments: https://cloud.google.com/blog/products/management-tools/how-to-deploy-vms-with-terraform-from-google-cloud-marketplace/ -->
That removes the Helm release,
the namespace and its volumes, and the node pools and cluster that the deployment created.
These are left behind:
- the APIs it enabled;
- the project's Model Garden model terms;
- logs already written to Cloud Logging.

If a delete fails midway, check for orphans:

```sh
gcloud compute disks list --filter="name~^pvc-"
gcloud compute forwarding-rules list
gcloud container clusters list
```

## Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| Policy pod `Pending`; `FailedScaleUp` / `ZONE_RESOURCE_POOL_EXHAUSTED` | No GPU in stock in the listed zones. | List more zones in `gpu_zones`, turn Spot off or on, try another region, or wait. The autoscaler keeps retrying. |
| Policy pod `Pending`; `Insufficient nvidia.com/gpu` and no scale-up | GPU quota is 0 for that type in the region. | Request quota (step 1.1). |
| Policy container exits with a CUDA driver error | The node driver is older than R580. | Keep the NVIDIA driver setting at `LATEST`. |
| Policy pod refuses to start: package check failed for this GPU | A GPU type that isn't supported. | Use L4 or RTX PRO 6000. |
| `401` from the edge | Missing or wrong key. The edge accepts the key as `Authorization: Bearer` or `x-api-key`. | Check the key the client sends (`ANTHROPIC_AUTH_TOKEN` for Claude Code), and that its SHA-256 is in the deployment. |
| `400` model not admitted | The client asked for a vendor model id. | Use the `arc-*` ids (section 5). |
| `404` on every turn | No model in `vertex_models` is enabled in Model Garden. | Step 1.2. |

## Support

Email help@rayline.ai. We answer during business hours. Include your deployment name, the region, and the
output of `kubectl -n rayline-arc get pods` with any error you saw.
