data "google_organization" "org" {
  domain = var.domain

  lifecycle {
    precondition {
      condition     = var.iam_policy == null || length(var.iam_members) == 0
      error_message = "Only one of iam_policy or iam_members may be specified."
    }
  }
}
