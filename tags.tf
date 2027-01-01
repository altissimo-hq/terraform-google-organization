resource "google_tags_tag_key" "keys" {
  for_each = var.tags

  parent       = local.org_name
  short_name   = each.key
  description  = each.value.description
  purpose      = each.value.purpose
  purpose_data = each.value.purpose_data

  depends_on = [
    google_organization_iam_policy.org,
    google_organization_iam_member.org,
  ]
}

resource "google_tags_tag_value" "values" {
  for_each = local.tag_values

  parent      = google_tags_tag_key.keys[each.value.key_name].id
  short_name  = each.value.short_name
  description = each.value.description
}
