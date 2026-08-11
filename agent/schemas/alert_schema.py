from pydantic import BaseModel

# Defines the metadata/labels associated with a Prometheus alert
class Labels(BaseModel):
    alertname: str
    namespace: str
    pod: str
    severity: str
    
# Defines human-readable details and descriptions for the alert
class AnnotationSchema(BaseModel):
    summary: str
    description: str

# Represents an individual alert item within the notification array
class AlertItem(BaseModel):
    status: str
    labels: Labels
    annotations: AnnotationSchema

# The root JSON payload structure received from Prometheus Alertmanager webhooks
class WebhookPayload(BaseModel):
    """The root JSON payload received from Prometheus Alertmanager webhooks."""
    status: str
    alerts: list[AlertItem]