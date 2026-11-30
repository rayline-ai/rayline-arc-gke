# NOTICE

Rayline ARC Router for Google Kubernetes Engine (release 1.0.0) is distributed as a Terraform module,
a Helm chart and seven container images. The images contain third-party software under its own licences,
summarised below. An SPDX SBOM for each image ships with each release (syft 1.57.0, generated
2026-11-25 from the release's pinned digests). The SBOMs are the complete list; this file names only
the main components.

## Images

| Image | Base | Main components (licence) |
|---|---|---|
| arc-cell | Ubuntu 24.04 (112 packages) | Rayline router (Go); Envoy-based data plane |
| arc-policy | Debian 12 (bookworm; 98 packages) | vLLM 0.33.0 (Apache-2.0), vllm-arc 0.1.2 (Apache-2.0), PyTorch (BSD-3-Clause), Triton (MIT), FlashInfer 0.7.2 (Apache-2.0), Hugging Face transformers (Apache-2.0), CPython 3.13 (PSF-2.0); NVIDIA CUDA runtime, cuBLAS, cuDNN, cuSPARSELt, NCCL and nvcc (NVIDIA licences, see below) |
| arc-policy-bundle | busybox 1.37.0 (GPL-2.0) | ARC-1.0 model weights (licensed under the EULA; derived from Qwen3.5-0.8B, Apache-2.0) and a Triton compile cache |
| agentgateway | Wolfi (glibc 2.44) | agentgateway v1.7.0 (Apache-2.0) |
| envoy | Ubuntu 22.04 | Envoy 1.34.14 (Apache-2.0) |
| redis | Debian 13 (trixie) | Valkey 8.1.11 (BSD-3-Clause) |
| python | Alpine 3.24 (29 packages) | CPython 3.13.18 (PSF-2.0), pip 26.2.2 (MIT), musl 1.2.6 (MIT), busybox 1.37.0 (GPL-2.0); used by the idle scale-down job and `helm test` |

## GPL and LGPL components

The images contain GPL- and LGPL-licensed operating-system packages, for example bash, coreutils,
glibc and busybox. Source for these packages is available from the Ubuntu, Debian, Wolfi and Alpine
package archives, at the versions listed in the SBOMs. [Counsel: is a written source offer also required, and
in what wording?]

## NVIDIA software

arc-policy redistributes NVIDIA CUDA runtime libraries, cuBLAS, cuDNN, cuSPARSELt, NCCL and nvcc
under NVIDIA's licence agreements. [Counsel: confirm that each of these, nvcc in particular, is on
NVIDIA's list of redistributable components for commercial distribution through a cloud marketplace,
and what attribution or flow-down terms the EULA must carry.]

## Known vulnerabilities

The images are scanned at each release. Some operating-system packages carry vulnerabilities for which
no fixed package has been published, for example libzstd1 CVE-2026-124851 in arc-policy's Debian 12
base. Images are rebuilt when fixes ship. This notice doesn't claim the images are free of known
vulnerabilities.

[Counsel: confirm the ARC-1.0 weights line: our weights are derived from Qwen3.5-0.8B (Apache-2.0) and
licensed under the EULA; does the EULA or this notice need to carry Apache-2.0 attribution for Qwen?]
