# Marketplace validates the module with `terraform plan -var-file=marketplace_test.tfvars`.
# Not set here (Marketplace supplies them): project_id, helm_chart_repo,
# helm_chart_name, helm_chart_version and every variable in schema.yaml.

create_cluster   = true
cluster_name     = "rayline-arc-mp-test"
cluster_location = "us-central1-b"

create_gpu_pool = true
gpu_zones       = ["us-central1-a", "us-central1-b", "us-central1-c"]
gpu_spot        = true
# The listing's declared routing GPU: one NVIDIA L4 on g2-standard-16.
gpu_accelerator_type = "nvidia-l4"
gpu_machine_type     = "g2-standard-16"
