from pydantic import BaseModel, EmailStr


class AuthUser(BaseModel):
    external_id: str
    email: EmailStr | None = None
    display_name: str | None = None
    provider: str
