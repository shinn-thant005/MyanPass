from __future__ import annotations

from typing import List, Literal, Optional

from pydantic import BaseModel, Field


class QueryRequest(BaseModel):
    query: str = Field(..., min_length=1)


class QueryFilters(BaseModel):
    profession: Optional[str] = None
    current_city: Optional[str] = None
    origin_city: Optional[str] = None
    sex: Optional[str] = None
    record_status: Optional[str] = None

    def has_any(self) -> bool:
        return any(
            v is not None and v.strip() != ""
            for v in (
                self.profession,
                self.current_city,
                self.origin_city,
                self.sex,
                self.record_status,
            )
        )


class QueryParseResponse(BaseModel):
    action: str = "family_tree"
    target_type: Optional[str] = None
    target_value: Optional[str] = None
    degree: Optional[int] = None
    display_fields: List[str] = Field(default_factory=list)
    clarification_reason: Optional[str] = None
    filters: Optional[QueryFilters] = None


class CrossCheckFinding(BaseModel):
    code: str
    severity: Literal["LOW", "MEDIUM", "HIGH", "CRITICAL"] = "MEDIUM"
    title: str
    description: str
    affectedNodeIds: List[int] = Field(default_factory=list)
    fieldName: Optional[str] = None
    expectedValue: Optional[str] = None
    actualValue: Optional[str] = None
    recommendation: Optional[str] = None


class CrossCheckResponse(BaseModel):
    riskScore: int = Field(default=0, ge=0, le=100)
    severity: Literal["LOW", "MEDIUM", "HIGH", "CRITICAL"] = "LOW"
    summary: str = ""
    findings: List[CrossCheckFinding] = Field(default_factory=list)
    aiStatus: str = "FASTAPI_AI_CONNECTED"
