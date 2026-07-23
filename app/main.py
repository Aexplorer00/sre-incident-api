# pyrefly: ignore [missing-import]
from fastapi import FastAPI, HTTPException, status
# pyrefly: ignore [missing-import]
from pydantic import BaseModel, Field
from typing import List, Optional
from enum import Enum
import uuid

app = FastAPI(
    title="SRE Incident Manager API",
    description="Production-grade incident tracking API deployed via GitHub Actions + OIDC",
    version="1.0.0"
)

class Severity(str, Enum):
    LOW      = "P4_LOW"
    MEDIUM   = "P3_MEDIUM"
    HIGH     = "P2_HIGH"
    CRITICAL = "P1_CRITICAL"

class IncidentCreate(BaseModel):
    title:       str      = Field(..., min_length=3, example="High CPU on Payment Service")
    service:     str      = Field(..., example="payment-service")
    severity:    Severity = Severity.MEDIUM
    description: Optional[str] = None

class IncidentUpdate(BaseModel):
    title:    Optional[str]      = None
    severity: Optional[Severity] = None
    resolved: Optional[bool]     = None

class IncidentResponse(IncidentCreate):
    id:       str
    resolved: bool = False

incidents_db = {}

@app.get("/health")
def health_check():
    return {"status": "healthy", "version": "1.0.0", "incidents": len(incidents_db)}

@app.post("/incidents", response_model=IncidentResponse, status_code=status.HTTP_201_CREATED)
def create_incident(incident: IncidentCreate):
    incident_id  = str(uuid.uuid4())[:8]
    new_incident = IncidentResponse(id=incident_id, resolved=False, **incident.model_dump())
    incidents_db[incident_id] = new_incident
    return new_incident

@app.get("/incidents", response_model=List[IncidentResponse])
def list_incidents(resolved: Optional[bool] = None):
    results = list(incidents_db.values())
    if resolved is not None:
        results = [i for i in results if i.resolved == resolved]
    return results

@app.get("/incidents/{incident_id}", response_model=IncidentResponse)
def get_incident(incident_id: str):
    if incident_id not in incidents_db:
        raise HTTPException(status_code=404, detail=f"Incident '{incident_id}' not found")
    return incidents_db[incident_id]

@app.patch("/incidents/{incident_id}", response_model=IncidentResponse)
def update_incident(incident_id: str, updates: IncidentUpdate):
    if incident_id not in incidents_db:
        raise HTTPException(status_code=404, detail=f"Incident '{incident_id}' not found")
    updated = incidents_db[incident_id].model_copy(update=updates.model_dump(exclude_unset=True))
    incidents_db[incident_id] = updated
    return updated

@app.delete("/incidents/{incident_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_incident(incident_id: str):
    if incident_id not in incidents_db:
        raise HTTPException(status_code=404, detail=f"Incident '{incident_id}' not found")
    del incidents_db[incident_id]
