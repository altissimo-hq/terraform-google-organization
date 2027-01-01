data "google_cloud_identity_group_lookup" "session_controls" {
  for_each = local.session_control_bindings

  group_key {
    id = each.key
  }
}

resource "google_access_context_manager_gcp_user_access_binding" "session_controls" {
  for_each = local.session_control_bindings

  organization_id = local.org_id
  group_key       = trimprefix(data.google_cloud_identity_group_lookup.session_controls[each.key].name, "groups/")

  dynamic "scoped_access_settings" {
    for_each = each.value.applications
    content {
      scope {
        client_scope {
          restricted_client_application {
            name = scoped_access_settings.value
          }
        }
      }
      active_settings {
        session_settings {
          session_length         = each.value.session_length
          session_length_enabled = each.value.session_length_enabled
          session_reauth_method  = each.value.session_reauth_method
          use_oidc_max_age       = each.value.use_oidc_max_age
        }
      }
    }
  }

  # Managing bindings requires roles/accesscontextmanager.gcpAccessAdmin, which
  # is commonly granted by this module's org IAM policy.
  depends_on = [
    google_organization_iam_policy.org,
    google_organization_iam_member.org,
  ]
}
