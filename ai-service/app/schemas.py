from __future__ import annotations

from typing import List, Literal, Optional

from pydantic import BaseModel, Field

DocumentType = Literal["AUTO", "FORM_66_6", "NRC"]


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


class ExtractedHousehold(BaseModel):
    serialNumber: Optional[str] = None
    thaKaSaBlock: Optional[str] = None
    laWaSheetNo: Optional[str] = None
    dateOfEntry: Optional[str] = None
    houseNo: Optional[str] = None
    street: Optional[str] = None
    ward: Optional[str] = None
    town: Optional[str] = None
    township: Optional[str] = None
    stateDivision: Optional[str] = None
    policeStation: Optional[str] = None


class ExtractedMember(BaseModel):
    fullNameEn: Optional[str] = None
    fullNameMm: Optional[str] = None
    sex: Optional[str] = None
    dateOfBirth: Optional[str] = None
    nrcNumber: Optional[str] = None
    occupation: Optional[str] = None
    currentCity: Optional[str] = None
    originCity: Optional[str] = None
    relationshipToHead: Optional[str] = None
    race: Optional[str] = None
    religion: Optional[str] = None
    nationality: Optional[str] = None
    fatherNameRaw: Optional[str] = None
    motherNameRaw: Optional[str] = None
    uidNumber: Optional[str] = None
    remark: Optional[str] = None


class DocumentExtractionResponse(BaseModel):
    docType: DocumentType = "FORM_66_6"
    household: ExtractedHousehold = Field(default_factory=ExtractedHousehold)
    members: List[ExtractedMember] = Field(default_factory=list)
    rawSummary: str = ""
    warnings: List[str] = Field(default_factory=list)
    aiStatus: str = "FASTAPI_AI_CONNECTED"
    confidence: float = 0.0
