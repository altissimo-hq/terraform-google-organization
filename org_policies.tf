# Organization-level policies (Org Policy v2 API).
resource "google_org_policy_policy" "org" {
  for_each = local.org_level_policies

  name   = "${local.org_name}/policies/${each.key}"
  parent = local.org_name

  dynamic "spec" {
    for_each = each.value.spec != null ? [each.value.spec] : []
    content {
      reset = spec.value.reset

      dynamic "rules" {
        for_each = spec.value.rules
        content {
          enforce    = rules.value.enforce != null ? (rules.value.enforce ? "TRUE" : "FALSE") : null
          allow_all  = rules.value.allow_all == true ? "TRUE" : null
          deny_all   = rules.value.deny_all == true ? "TRUE" : null
          parameters = rules.value.parameters

          dynamic "values" {
            for_each = rules.value.allowed_values != null || rules.value.denied_values != null ? [1] : []
            content {
              allowed_values = rules.value.allowed_values != null ? [
                for v in rules.value.allowed_values :
                replace(replace(replace(v, "DOMAIN", local.domain), "ORG_ID", local.org_id), "CUSTOMER_ID", local.directory_customer_id)
              ] : null
              denied_values = rules.value.denied_values != null ? [
                for v in rules.value.denied_values :
                replace(replace(replace(v, "DOMAIN", local.domain), "ORG_ID", local.org_id), "CUSTOMER_ID", local.directory_customer_id)
              ] : null
            }
          }

          dynamic "condition" {
            for_each = rules.value.condition != null ? [rules.value.condition] : []
            content {
              expression  = condition.value.expression
              title       = condition.value.title
              description = condition.value.description
              location    = condition.value.location
            }
          }
        }
      }
    }
  }

  dynamic "dry_run_spec" {
    for_each = each.value.dry_run_spec != null ? [each.value.dry_run_spec] : []
    content {
      reset = dry_run_spec.value.reset

      dynamic "rules" {
        for_each = dry_run_spec.value.rules
        content {
          enforce    = rules.value.enforce != null ? (rules.value.enforce ? "TRUE" : "FALSE") : null
          allow_all  = rules.value.allow_all == true ? "TRUE" : null
          deny_all   = rules.value.deny_all == true ? "TRUE" : null
          parameters = rules.value.parameters

          dynamic "values" {
            for_each = rules.value.allowed_values != null || rules.value.denied_values != null ? [1] : []
            content {
              allowed_values = rules.value.allowed_values != null ? [
                for v in rules.value.allowed_values :
                replace(replace(replace(v, "DOMAIN", local.domain), "ORG_ID", local.org_id), "CUSTOMER_ID", local.directory_customer_id)
              ] : null
              denied_values = rules.value.denied_values != null ? [
                for v in rules.value.denied_values :
                replace(replace(replace(v, "DOMAIN", local.domain), "ORG_ID", local.org_id), "CUSTOMER_ID", local.directory_customer_id)
              ] : null
            }
          }

          dynamic "condition" {
            for_each = rules.value.condition != null ? [rules.value.condition] : []
            content {
              expression  = condition.value.expression
              title       = condition.value.title
              description = condition.value.description
              location    = condition.value.location
            }
          }
        }
      }
    }
  }

  depends_on = [
    google_organization_iam_policy.org,
    google_organization_iam_member.org,
  ]
}

# Per-project and per-folder overrides for organization policies.
resource "google_org_policy_policy" "overrides" {
  for_each = local.org_policy_overrides

  parent = startswith(each.value.target, "folder:") ? lookup(local.all_folder_names, trimprefix(each.value.target, "folder:"), "") : each.value.target
  name   = "${startswith(each.value.target, "folder:") ? lookup(local.all_folder_names, trimprefix(each.value.target, "folder:"), "") : each.value.target}/policies/${each.value.constraint}"

  dynamic "spec" {
    for_each = each.value.spec != null ? [each.value.spec] : []
    content {
      inherit_from_parent = spec.value.inherit_from_parent
      reset               = spec.value.reset

      dynamic "rules" {
        for_each = spec.value.rules
        content {
          enforce    = rules.value.enforce != null ? (rules.value.enforce ? "TRUE" : "FALSE") : null
          allow_all  = rules.value.allow_all == true ? "TRUE" : null
          deny_all   = rules.value.deny_all == true ? "TRUE" : null
          parameters = rules.value.parameters

          dynamic "values" {
            for_each = rules.value.allowed_values != null || rules.value.denied_values != null ? [1] : []
            content {
              allowed_values = rules.value.allowed_values != null ? [
                for v in rules.value.allowed_values :
                replace(replace(replace(v, "DOMAIN", local.domain), "ORG_ID", local.org_id), "CUSTOMER_ID", local.directory_customer_id)
              ] : null
              denied_values = rules.value.denied_values != null ? [
                for v in rules.value.denied_values :
                replace(replace(replace(v, "DOMAIN", local.domain), "ORG_ID", local.org_id), "CUSTOMER_ID", local.directory_customer_id)
              ] : null
            }
          }

          dynamic "condition" {
            for_each = rules.value.condition != null ? [rules.value.condition] : []
            content {
              expression  = condition.value.expression
              title       = condition.value.title
              description = condition.value.description
              location    = condition.value.location
            }
          }
        }
      }
    }
  }

  dynamic "dry_run_spec" {
    for_each = each.value.dry_run_spec != null ? [each.value.dry_run_spec] : []
    content {
      inherit_from_parent = dry_run_spec.value.inherit_from_parent
      reset               = dry_run_spec.value.reset

      dynamic "rules" {
        for_each = dry_run_spec.value.rules
        content {
          enforce    = rules.value.enforce != null ? (rules.value.enforce ? "TRUE" : "FALSE") : null
          allow_all  = rules.value.allow_all == true ? "TRUE" : null
          deny_all   = rules.value.deny_all == true ? "TRUE" : null
          parameters = rules.value.parameters

          dynamic "values" {
            for_each = rules.value.allowed_values != null || rules.value.denied_values != null ? [1] : []
            content {
              allowed_values = rules.value.allowed_values != null ? [
                for v in rules.value.allowed_values :
                replace(replace(replace(v, "DOMAIN", local.domain), "ORG_ID", local.org_id), "CUSTOMER_ID", local.directory_customer_id)
              ] : null
              denied_values = rules.value.denied_values != null ? [
                for v in rules.value.denied_values :
                replace(replace(replace(v, "DOMAIN", local.domain), "ORG_ID", local.org_id), "CUSTOMER_ID", local.directory_customer_id)
              ] : null
            }
          }

          dynamic "condition" {
            for_each = rules.value.condition != null ? [rules.value.condition] : []
            content {
              expression  = condition.value.expression
              title       = condition.value.title
              description = condition.value.description
              location    = condition.value.location
            }
          }
        }
      }
    }
  }

  lifecycle {
    precondition {
      condition     = !startswith(each.value.target, "folder:") || contains(keys(local.all_folder_names), trimprefix(each.value.target, "folder:"))
      error_message = "Org policy override target \"${each.value.target}\" for \"${each.value.constraint}\" references a folder key not defined in var.folders."
    }
  }

  depends_on = [
    google_organization_iam_policy.org,
    google_organization_iam_member.org,
    google_org_policy_policy.org,
  ]
}
