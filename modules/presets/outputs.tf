output "org_policies_baseline" {
  description = "Enterprise-foundation baseline organization policies map ready to pass to the root module's `org_policies` input."
  value       = local.org_policies_baseline
}

output "org_policies_baseline_dry_run" {
  description = "Dry-run (`dry_run_spec`) version of `org_policies_baseline` for auditing existing orgs before enforcing."
  value       = local.org_policies_baseline_dry_run
}

output "org_policies_strict" {
  description = "Stricter organization policies (`compute.disableSerialPortAccess`, `compute.vmExternalIpAccess` deny_all, `sql.restrictPublicIp`) ready to merge into `org_policies`."
  value       = local.org_policies_strict
}

output "org_policies_strict_dry_run" {
  description = "Dry-run (`dry_run_spec`) version of `org_policies_strict` for auditing violations before enforcing."
  value       = local.org_policies_strict_dry_run
}

output "iam_policy_gcp_groups" {
  description = "Standard `gcp-*` Cloud Identity group organization IAM bindings (`role => [members]` using `DOMAIN` placeholders), union-merged and deduplicated with `extra_iam_policy`."
  value       = local.iam_policy_gcp_groups
}

output "audit_configs_all_services" {
  description = "Cloud Audit Logs configuration enabling `ADMIN_READ`, `DATA_READ`, and `DATA_WRITE` on `allServices`."
  value = [
    {
      service   = "allServices"
      log_types = ["ADMIN_READ", "DATA_READ", "DATA_WRITE"]
    }
  ]
}

output "audit_configs_admin_read" {
  description = "Cloud Audit Logs configuration enabling only `ADMIN_READ` on `allServices` (avoids Data Access log ingestion costs)."
  value = [
    {
      service   = "allServices"
      log_types = ["ADMIN_READ"]
    }
  ]
}

output "tags_environment" {
  description = "Standard `environment` Resource Manager tag key and values map ready to pass to the root module's `tags` input."
  value = {
    environment = {
      description = "Environment designation for projects and folders."
      values      = var.environment_tag_values
    }
  }
}

output "session_control_exempt" {
  description = "Cloud Session Control binding map exempting `gcp-session-exempt@DOMAIN` from reauthentication on Google Cloud SDK and Cloud Console."
  value = {
    "gcp-session-exempt@DOMAIN" = {}
  }
}
