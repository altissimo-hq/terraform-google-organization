resource "google_logging_organization_sink" "sinks" {
  for_each = var.log_sinks

  name               = each.key
  org_id             = local.org_id
  destination        = each.value.destination
  description        = each.value.description
  filter             = each.value.filter
  include_children   = each.value.include_children
  intercept_children = each.value.intercept_children
  disabled           = each.value.disabled

  dynamic "bigquery_options" {
    for_each = each.value.bigquery_options != null ? [each.value.bigquery_options] : []
    content {
      use_partitioned_tables = bigquery_options.value.use_partitioned_tables
    }
  }

  dynamic "exclusions" {
    for_each = each.value.exclusions
    content {
      name        = exclusions.value.name
      filter      = exclusions.value.filter
      description = exclusions.value.description
      disabled    = exclusions.value.disabled
    }
  }

  depends_on = [
    google_organization_iam_policy.org,
    google_organization_iam_member.org,
  ]
}
