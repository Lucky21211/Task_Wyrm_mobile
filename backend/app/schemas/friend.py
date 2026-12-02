from pydantic import BaseModel, EmailStr


class AddFriendRequest(BaseModel):
    email: EmailStr


class FriendResponse(BaseModel):
    id: str
    name: str
    email: str | None
    points: int
    completed_tasks: int
    level: int
    streak_days: int