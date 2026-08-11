import json
from schemas.alert_schema import WebhookPayload

# Open Payload File 
with open("test-alert.json","r") as file:
    alert = json.load(file)
    
#   first_alert = alert.get("alerts", [])[0]

# pod = first_alert.get("labels", {}).get("pod", "Unknown")
# severity = first_alert.get("labels", {}).get("severity", "Unknown")
# description = first_alert.get("annotations", {}).get("description", "Unknown")

# The dictionary Lookup above is replaced with the class validation of the 
# strict data structure contract
# VALIDATION STEP
# The ** unpacks the dict into fields.
validated = WebhookPayload(**alert)

print("\n Payload validated.")
print(f"Pod: {validated.alerts[0].labels.pod}")
print(f"Severity: {validated.alerts[0].labels.severity}")
print(f"Description: {validated.alerts[0].annotations.description}")