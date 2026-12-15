variable "repository_name" {
  description = "Name of the ECR repository (shared across environments when promoting the same image digest)."
  type        = string
}

variable "image_tag_mutability" {
  description = "Tag mutability setting for the repository."
  type        = string
  default     = "IMMUTABLE"

  validation {
    condition     = contains(["MUTABLE", "IMMUTABLE"], var.image_tag_mutability)
    error_message = "image_tag_mutability must be MUTABLE or IMMUTABLE."
  }
}

variable "scan_on_push" {
  description = "Scan images on push (basic scanning)."
  type        = bool
  default     = true
}

variable "force_delete" {
  description = "Allow repository deletion even when it contains images."
  type        = bool
  default     = false
}

variable "untagged_image_expire_days" {
  description = "Days after which untagged images are expired. Tagged images are not affected."
  type        = number
  default     = 30
}

variable "tags" {
  description = "Tags applied to the ECR repository."
  type        = map(string)
  default     = {}
}