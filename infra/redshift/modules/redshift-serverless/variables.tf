variable "namespace_name" {
  type = string
}

variable "workgroup_name" {
  type = string
}

variable "db_name" {
  type = string
}

variable "base_capacity" {
  description = "RPU capacity for the workgroup"
  type        = number
  default     = 4
}

variable "max_capacity" {
  description = "RPU capacity for the workgroup"
  type        = number
  default     = 4
}

variable "max_query_execution_time" {
  description = "Maximum query execution time in seconds"
  type        = number
  default     = 300 # default to 5 minutes
}

variable "environment" {
  type = string
}

variable "subnet_ids" {
  type = list(string)
}

variable "security_group_ids" {
  type = list(string)
}

variable "compute_limit_amount" {
  description = "Consumed RPU-hours per month for the workgroup"
  type        = number
  default     = 60
}

variable "data_limit_amount" {
  description = "Terabytes (TB) of data transferred between Regions in cross-account sharing"
  type        = number
  default     = 1 # TB
}

variable "glue_database_arns" {
  description = "List of Glue database ARNs the namespace IAM role can access"
  type        = list(string)
  default     = ["*"]
}

variable "s3_bucket_arns" {
  description = "List of S3 bucket ARNs backing the Glue tables (include both bucket and prefix ARNs)"
  type        = list(string)
  default     = ["*"]
}

variable "unload_clean_arns" {
  description = "S3 object ARNs the namespace IAM role can delete, for an UNLOAD with CLEANPATH, such as orcavault's unload_schema"
  type        = list(string)
  default     = []
}
