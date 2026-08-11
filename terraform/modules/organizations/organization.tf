#  Organization Resource Block (Creates the root within the org)

resource "aws_organizations_organization" "org" {
  # Enables trusted integration with AWS security services
  # (CloudTrail, Config, GuardDuty, Security Hub).
  #
  # Think of AWS Organizations as the door:
  # when these AWS services knock, aws_service_access_principals
  # allows them to integrate with the organization.
  #
  # NOTE: This does not give these services access to all resources.
  # It only enables organization-level integration.
  aws_service_access_principals = [
    "cloudtrail.amazonaws.com",
    "config.amazonaws.com",
    "guardduty.amazonaws.com",
    "securityhub.amazonaws.com"
  ]
  # activates policy engines globally
  enabled_policy_types = ["SERVICE_CONTROL_POLICY","SECURITYHUB_POLICY"]
  
  # You are enabling all advanced features. Without this, you only get basic consolidated billing. 
  # (like consolidated billing and advanced security controls
  # With "ALL", you unlock the ability to manage accounts programmatically, 
  # apply cross-account guardrails, and enforce centralized governance.
  feature_set = "ALL"
}