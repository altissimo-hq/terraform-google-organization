locals {

  # create a map of permissions that get assigned at the org level to the admin user
  admin_iam_policy_map = {
    "user:${var.admin_user}@${var.domain}" = var.admin_roles
  }

  # create a map of permissions that get assigned at the org level to the entire domain
  domain_iam_policy_map = {
    "domain:${var.domain}" = var.domain_roles
  }

  # create a map of permissions that get assigned at the org level to each group
  group_iam_policy_map = {
    for group, config in var.groups : "group:${group}@${var.domain}" => coalesce(config.roles, [])
  }

  # merge the maps and transpose
  iam_policy_bindings = transpose(merge(
    local.admin_iam_policy_map,
    local.domain_iam_policy_map,
    local.group_iam_policy_map,
  ))

  # Principals allowed to impersonate the terraform service account
  terraform_impersonators = distinct(concat(
    ["user:${var.admin_user}@${var.domain}"],
    var.terraform_impersonators != null
    ? var.terraform_impersonators
    : (
      contains(keys(var.groups), "gcp-organization-admins")
      ? ["group:${google_cloud_identity_group.groups["gcp-organization-admins"].group_key[0].id}"]
      : []
    ),
  ))
}

output "iam_policy_bindings" {
  description = "IAM policy bindings for the organization."
  value       = local.iam_policy_bindings
}
