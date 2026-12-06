variable "hsts_max_age_sec" {
  description = "Strict-Transport-Security max-age in seconds. Start short (300), then a day (86400), then a year. WARNING: raising it cannot be undone for visitors who already saw the longer value; browsers keep it until it expires."
  type        = number
  default     = 300

  validation {
    condition     = var.hsts_max_age_sec >= 0
    error_message = "hsts_max_age_sec must not be negative."
  }
}
