from pydantic import BaseModel


class Labels(BaseModel):
    alertname: str
    namespace: str
    pod: str
    severity: str
    
    
class AnnotationSchema(BaseModel):
    summary: str
    description: str
    
class AlertItem(BaseModel):
    status: str
    labels: Labels
    annotations: AnnotationSchema
    
class WebhookPayload(BaseModel):
    """The root JSON payload received from Prometheus Alertmanager webhooks."""
    status: str
    alerts: list[AlertItem]