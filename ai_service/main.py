from fastapi import FastAPI
from pydantic import BaseModel
from typing import List, Optional
import numpy as np

app = FastAPI(title="ForgePulse Industrial AI Engine")

class TelemetryPoint(BaseModel):
    temperature_c: float
    vibration_mm_s: float
    pressure_bar: float
    cycle_time_sec: Optional[float] = None

class DiagnosisRequest(BaseModel):
    asset_code: str
    sector: str
    telemetry: List[TelemetryPoint]
    sop_reference: str
    sop_text: str

@app.post("/analyze")
def analyze_asset(req: DiagnosisRequest):
    temps = [t.temperature_c for t in req.telemetry]
    vibs = [t.vibration_mm_s for t in req.telemetry]
    
    temp_delta = round(temps[-1] - temps[0], 2) if len(temps) > 1 else 0.0
    vib_latest = vibs[-1] if vibs else 0.0
    
    z_score = float((vib_latest - np.mean(vibs)) / (np.std(vibs) + 1e-5)) if len(vibs) > 1 else 0.0
    risk_score = min(98, int(45 + (vib_latest * 4.5) + (temp_delta * 1.2)))
    
    if req.sector == "Oil & Gas":
        root_cause = (
            f"Vibration rose to {vib_latest} mm/s with +{temp_delta}°C thermal climb, "
            "matching mechanical seal/bearing degradation signature."
        )
        action = "Shift load to standby unit, inspect lube oil viscosity, and schedule seal replacement."
    else:
        cycle_latest = req.telemetry[-1].cycle_time_sec or 45.0
        root_cause = (
            f"Cycle time drifted to {cycle_latest}s with +{temp_delta}°C servo temp rise, "
            "indicating electrode cap wear and cooling loop restriction."
        )
        action = "Trigger automated tip-dress cycle and verify coolant line pressure."

    return {
        "asset_code": req.asset_code,
        "risk_score": risk_score,
        "anomaly_z_score": round(z_score, 2),
        "root_cause": root_cause,
        "recommended_action": action,
        "citation": req.sop_reference,
        "grounded_excerpt": req.sop_text,
        "confidence": 0.91
    }