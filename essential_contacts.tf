resource "google_essential_contacts_contact" "contacts" {
  for_each = local.essential_contacts

  parent                              = local.org_name
  email                               = each.key
  language_tag                        = each.value.language_tag
  notification_category_subscriptions = each.value.notification_category_subscriptions

  # Wait for org IAM (roles/essentialcontacts.admin) and org policies
  # (essentialcontacts.allowedContactDomains) before creating contacts.
  depends_on = [
    google_organization_iam_policy.org,
    google_organization_iam_member.org,
    google_org_policy_policy.org,
  ]
}
