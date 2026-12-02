from pydantic import BaseModel


class Standing(BaseModel):
    id: str
    name: str
    score: int


class ChallengeResponse(BaseModel):
    id: str
    kind: str
    title: str
    subtitle: str
    status: str
    progress: float
    participants: int
    standings: list[Standing]
    goal: int