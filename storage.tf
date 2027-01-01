resource "google_storage_bucket" "terraform" {
  count    = var.create_terraform_project ? 1 : 0
  name     = "${var.project_prefix}-terraform"
  location = var.terraform_state_bucket_location
  project  = module.terraform[0].project_id
  labels   = var.labels

  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"

  versioning {
    enabled = true
  }

  lifecycle_rule {
    action {
      type = "Delete"
    }
    condition {
      num_newer_versions = 10
      with_state         = "ARCHIVED"
    }
  }
}
