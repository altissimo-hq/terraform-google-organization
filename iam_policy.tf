# Authoritative organization IAM policy: replaces every binding (and audit
# config) on the organization. iam_policy = null (the default) leaves the
# authoritative policy unmanaged when never set. Switching an already-managed
# iam_policy back to null destroys this resource and wipes live org IAM; run
# `terraform state rm` first if you want to stop managing it.
data "google_iam_policy" "org" {
  count = var.iam_policy == null ? 0 : 1

  dynamic "audit_config" {
    for_each = var.audit_configs
    content {
      service = audit_config.value.service

      dynamic "audit_log_configs" {
        for_each = audit_config.value.log_types
        content {
          log_type = audit_log_configs.value
          exempted_members = [
            for member in audit_config.value.exempted_members :
            strcontains(member, "ORG_ID") ? replace(strcontains(member, "DOMAIN") ? replace(member, "DOMAIN", local.domain) : member, "ORG_ID", local.org_id) : (strcontains(member, "DOMAIN") ? replace(member, "DOMAIN", local.domain) : member)
          ]
        }
      }
    }
  }

  dynamic "binding" {
    for_each = local.iam_policy_bindings
    content {
      role    = binding.key
      members = binding.value
    }
  }
}

resource "google_organization_iam_policy" "org" {
  count       = var.iam_policy == null ? 0 : 1
  org_id      = local.org_id
  policy_data = data.google_iam_policy.org[0].policy_data

  lifecycle {
    precondition {
      condition     = var.allow_empty_org_admin || length(lookup(local.iam_policy_bindings, "roles/resourcemanager.organizationAdmin", [])) > 0
      error_message = "Authoritative iam_policy must grant roles/resourcemanager.organizationAdmin to at least one member to prevent locking out the organization (set allow_empty_org_admin = true to override)."
    }
  }
}

# Additive organization IAM members: ensures each listed role/member pair is
# present without removing other bindings. Mutually exclusive with iam_policy.
resource "google_organization_iam_member" "org" {
  for_each = local.iam_member_bindings

  org_id = local.org_id
  role   = each.value.role
  member = each.value.member
}

# Standalone audit log configs used when iam_policy is null so audit_configs
# work in both authoritative and additive/unmanaged IAM modes.
resource "google_organization_iam_audit_config" "org" {
  for_each = local.standalone_audit_configs

  org_id  = local.org_id
  service = each.value.service

  dynamic "audit_log_config" {
    for_each = each.value.log_types
    content {
      log_type = audit_log_config.value
      exempted_members = [
        for member in each.value.exempted_members :
        strcontains(member, "ORG_ID") ? replace(strcontains(member, "DOMAIN") ? replace(member, "DOMAIN", local.domain) : member, "ORG_ID", local.org_id) : (strcontains(member, "DOMAIN") ? replace(member, "DOMAIN", local.domain) : member)
      ]
    }
  }
}
