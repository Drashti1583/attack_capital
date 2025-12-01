import os
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from contextlib import asynccontextmanager
from pydantic import BaseModel, Field
from typing import List, Optional, Dict, Any
from datetime import datetime
import uuid
import os

# Import routers
from app.api.endpoints import upload, patients

# Create application
app = FastAPI(
    title="Medical Transcription API",
    description="Backend API for the Medical Transcription App",
    version="1.0.0",
    docs_url="/docs",
    redoc_url="/redoc",
)

# Enable CORS
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],  # In production, replace with specific origins
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Include routers
app.include_router(upload.router, prefix="/api", tags=["Upload"])
app.include_router(patients.router, prefix="/api", tags=["Patients"])

# Health check endpoint
@app.get("/health", tags=["Health"])
async def health_check():
    """Health check endpoint to verify the API is running."""
    return {"status": "ok", "message": "API is running"}

# Root endpoint
@app.get("/", include_in_schema=False)
async def root():
    """Root endpoint that redirects to the API documentation."""
    return {
        "message": "Medical Transcription API",
        "docs": "/docs",
        "version": "1.0.0"
    }

# Error handlers
@app.exception_handler(404)
async def not_found_exception_handler(request, exc):
    return JSONResponse(
        status_code=404,
        content={"detail": "The requested resource was not found"},
    )

@app.exception_handler(500)
async def server_error_exception_handler(request, exc):
    return JSONResponse(
        status_code=500,
        content={"detail": "Internal server error occurred"},
    )

# In-memory storage (replace with database in production)
db = {
    "sessions": {},
    "chunks": {},
    "patients": {},
    "users": {}
}

# Models
class User(BaseModel):
    id: str = Field(default_factory=lambda: str(uuid.uuid4()))
    name: str
    email: str
    created_at: datetime = Field(default_factory=datetime.utcnow)

class Patient(BaseModel):
    id: str = Field(default_factory=lambda: str(uuid.uuid4()))
    user_id: str
    name: str
    date_of_birth: Optional[str] = None
    gender: Optional[str] = None
    medical_history: Optional[str] = None
    created_at: datetime = Field(default_factory=datetime.utcnow)
    updated_at: datetime = Field(default_factory=datetime.utcnow)

class Session(BaseModel):
    id: str = Field(default_factory=lambda: str(uuid.uuid4()))
    patient_id: str
    user_id: str
    status: str = "active"  # active, completed, failed
    created_at: datetime = Field(default_factory=datetime.utcnow)
    updated_at: datetime = Field(default_factory=datetime.utcnow)
    ended_at: Optional[datetime] = None

class Chunk(BaseModel):
    id: str = Field(default_factory=lambda: str(uuid.uuid4()))
    session_id: str
    chunk_number: int
    total_chunks: int
    status: str = "uploaded"  # uploaded, processing, completed, failed
    created_at: datetime = Field(default_factory=datetime.utcnow)
    updated_at: datetime = Field(default_factory=datetime.utcnow)

# Request/Response Models
class CreateSessionRequest(BaseModel):
    patient_id: str
    user_id: str

class CreateSessionResponse(BaseModel):
    session_id: str
    status: str
    created_at: datetime

class PresignedUrlRequest(BaseModel):
    session_id: str
    chunk_number: int
    total_chunks: int
    file_extension: str = "wav"

class PresignedUrlResponse(BaseModel):
    url: str
    method: str = "PUT"
    headers: Optional[Dict[str, str]] = None

class NotifyChunkUploadedRequest(BaseModel):
    session_id: str
    chunk_number: int
    file_key: str

class AddPatientRequest(BaseModel):
    user_id: str
    name: str
    date_of_birth: Optional[str] = None
    gender: Optional[str] = None
    medical_history: Optional[str] = None

# This will run when the application starts
@asynccontextmanager
async def lifespan(app: FastAPI):
    # Startup: Initialize resources
    print("Starting up...")
    
    # Create uploads directory if it doesn't exist
    os.makedirs("uploads", exist_ok=True)
    
    # Add a test user
    user_id = str(uuid.uuid4())
    db["users"][user_id] = {
        "id": user_id,
        "name": "Test User",
        "email": "test@example.com",
        "created_at": datetime.utcnow().isoformat()
    }
    
    # Add a test patient
    patient_id = str(uuid.uuid4())
    db["patients"][patient_id] = {
        "id": patient_id,
        "user_id": user_id,
        "name": "John Doe",
        "date_of_birth": "1980-01-01",
        "gender": "male",
        "medical_history": "Hypertension, Type 2 Diabetes",
        "created_at": datetime.utcnow().isoformat(),
        "updated_at": datetime.utcnow().isoformat()
    }

    yield
    
    # Shutdown: Clean up resources
    print("Shutting down...")
