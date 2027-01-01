data "google_organization" "org" {
  domain       = var.domain
  organization = var.org_id != null ? "organizations/${var.org_id}" : null

  lifecycle {
    precondition {
      condition     = (var.domain != null) != (var.org_id != null)
      error_message = "Specify exactly one of domain or org_id."
    }
    precondition {
      condition     = var.iam_policy == null || length(var.iam_members) == 0
      error_message = "Only one of iam_policy or iam_members may be specified."
    }
  }
}
