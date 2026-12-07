from datetime import datetime, timedelta, timezone
from hashlib import pbkdf2_hmac
from hmac import compare_digest
from secrets import token_bytes, token_urlsafe
from typing import Annotated
from uuid import uuid4

import jwt
from fastapi import Depends, HTTPException, Request
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy import select
from sqlalchemy.engine import Connection
from sqlalchemy.orm import Session

from .database import get_db, get_write_db
from .models import AppSetting, User
from .schemas import AuthResponse, UserProfile

bearer = HTTPBearer(auto_error=False, scheme_name="BearerAuth", bearerFormat="JWT")
Credentials = Annotated[HTTPAuthorizationCredentials | None, Depends(bearer)]
Db = Annotated[Session, Depends(get_db, scope="function")]
WriteDb = Annotated[Session, Depends(get_write_db, scope="function")]

PBKDF2_ITERATIONS = 600_000
JWT_ALGORITHM = "HS256"
JWT_ISSUER = "ai-pulse"


def load_signing_key(connection: Connection, configured_secret: str) -> str:
    if configured_secret:
        return configured_secret
    table = AppSetting.__table__
    key = connection.scalar(select(table.c.value).where(table.c.key == "jwt_secret"))
    if key is None:
        key = token_urlsafe(48)
        connection.execute(table.insert().values(key="jwt_secret", value=key))
    return key


def hash_password(password: str) -> str:
    salt = token_bytes(16)
    digest = pbkdf2_hmac("sha256", password.encode(), salt, PBKDF2_ITERATIONS)
    return f"pbkdf2_sha256${PBKDF2_ITERATIONS}${salt.hex()}${digest.hex()}"


def verify_password(password: str, stored: str | None) -> bool:
    if stored is None:
        pbkdf2_hmac("sha256", password.encode(), bytes(16), PBKDF2_ITERATIONS)
        return False
    try:
        scheme, iterations, salt, expected = stored.split("$")
        if scheme != "pbkdf2_sha256":
            return False
        digest = pbkdf2_hmac("sha256", password.encode(), bytes.fromhex(salt), int(iterations))
        return compare_digest(digest, bytes.fromhex(expected))
    except ValueError:
        return False


def unauthorized(message: str = "Invalid or expired access token") -> HTTPException:
    return HTTPException(401, message, headers={"WWW-Authenticate": "Bearer"})


def auth_response(user: User, key: str) -> AuthResponse:
    now = datetime.now(timezone.utc)
    token = jwt.encode(
        {
            "sub": user.id,
            "guest": user.is_guest,
            "iat": now,
            "exp": now + timedelta(days=30),
            "iss": JWT_ISSUER,
            "jti": str(uuid4()),
        },
        key,
        algorithm=JWT_ALGORITHM,
    )
    return AuthResponse(access_token=token, user=UserProfile.model_validate(user))


def user_from_token(db: Session, token: str, key: str) -> User:
    try:
        claims = jwt.decode(
            token,
            key,
            algorithms=[JWT_ALGORITHM],
            issuer=JWT_ISSUER,
            options={"require": ["sub", "guest", "iat", "exp", "iss", "jti"]},
        )
    except jwt.InvalidTokenError as exc:
        raise unauthorized() from exc
    user = db.get(User, claims["sub"])
    if user is None or claims["guest"] is not user.is_guest:
        raise unauthorized()
    return user


def authenticate(request: Request, credentials: HTTPAuthorizationCredentials | None, db: Session) -> User:
    if credentials is None:
        raise unauthorized("Bearer token required")
    return user_from_token(db, credentials.credentials, request.app.state.signing_key)


def current_user(request: Request, credentials: Credentials, db: Db) -> User:
    return authenticate(request, credentials, db)


def writable_user(request: Request, credentials: Credentials, db: WriteDb) -> User:
    return authenticate(request, credentials, db)


CurrentUser = Annotated[User, Depends(current_user)]
WritableUser = Annotated[User, Depends(writable_user)]
