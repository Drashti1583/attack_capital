"""API endpoints for managing patients and their sessions."""

import uuid
from datetime import datetime
from typing import Dict, List, Optional

from fastapi import APIRouter, HTTPException, status
from pydantic import BaseModel, Field

router = APIRouter()

# In-memory storage for demo (replace with database in production)
patients_db: Dict[str, dict] = {}
patient_sessions: Dict[str, List[str]] = {}

# Pydantic models for request/response validation
class PatientCreate(BaseModel):
    """Model for creating a new patient."""
    name: str = Field(..., min_length=1, max_length=100)
    age: int = Field(..., ge=0, le=120)
    gender: str = Field(..., min_length=1, max_length=20)
    doctor_id: str = Field(..., min_length=1)
    notes: Optional[str] = None

class PatientResponse(PatientCreate):
    """Response model for patient data."""
    id: str
    created_at: datetime

@router.post("/v1/patients", response_model=PatientResponse, status_code=status.HTTP_201_CREATED)
async def create_patient(patient: PatientCreate):
    """
    Create a new patient record.
    
    Args:
        patient: Patient data
        
    Returns:
        PatientResponse: The created patient record
    """
    patient_id = str(uuid.uuid4())
    now = datetime.utcnow()
    
    patient_data = patient.dict()
    patient_data["id"] = patient_id
    patient_data["created_at"] = now
    
    patients_db[patient_id] = patient_data
    patient_sessions[patient_id] = []
    
    return patient_data

@router.get("/v1/patients/{patient_id}", response_model=PatientResponse)
async def get_patient(patient_id: str):
    """
    Get a patient by ID.
    
    Args:
        patient_id: ID of the patient to retrieve
        
    Returns:
        PatientResponse: The requested patient record
    """
    if patient_id not in patients_db:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Patient not found"
        )
    
    return patients_db[patient_id]

@router.get("/v1/patients", response_model=List[PatientResponse])
async def list_patients(doctor_id: str):
    """
    List all patients for a specific doctor.
    
    Args:
        doctor_id: ID of the doctor
        
    Returns:
        List[PatientResponse]: List of patients for the doctor
    """
    return [
        patient for patient in patients_db.values() 
        if patient["doctor_id"] == doctor_id
    ]

@router.get("/v1/fetch-session-by-patient/{patient_id}")
async def get_patient_sessions(patient_id: str):
    """
    Get all sessions for a specific patient.
    
    Args:
        patient_id: ID of the patient
        
    Returns:
        dict: List of session IDs for the patient
    """
    if patient_id not in patients_db:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Patient not found"
        )
    
    # In a real implementation, this would return full session details
    return {
        "patient_id": patient_id,
        "sessions": patient_sessions.get(patient_id, [])
    }

@router.post("/v1/add-patient-ext", response_model=PatientResponse, status_code=status.HTTP_201_CREATED)
async def add_patient_ext(
    name: str,
    age: int,
    gender: str,
    doctor_id: str,
    notes: Optional[str] = None
):
    """
    Alternative endpoint to add a patient using form data.
    
    This is provided for compatibility with the API spec.
    """
    patient = PatientCreate(
        name=name,
        age=age,
        gender=gender,
        doctor_id=doctor_id,
        notes=notes
    )
    
    return await create_patient(patient)
