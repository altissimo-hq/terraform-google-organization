output "org" {
  description = "Google Organization Resource"
  value       = data.google_organization.org
}

output "terraform_project" {
  description = "Terraform Project Module"
  value       = var.create_terraform_project ? module.terraform[0] : null
}

output "terraform_state_bucket" {
  description = "Name of the Terraform state bucket, or null when create_terraform_project is false"
  value       = var.create_terraform_project ? google_storage_bucket.terraform[0].name : null
}

output "folders" {
  description = "Top-level folders, keyed by name (map of folder objects)"
  value       = module.folders.folders
}

output "groups" {
  description = "Cloud Identity groups, keyed by name (map of objects with id and email)"
  value = {
    for key, group in google_cloud_identity_group.groups : key => {
      id    = group.id
      email = group.group_key[0].id
    }
  }
}

output "projects" {
  description = "Shared projects, keyed by name (map of objects with project_id, number and name)"
  value = {
    for key, project in module.project : key => {
      project_id = project.project_id
      number     = project.number
      name       = project.name
    }
  }
}
