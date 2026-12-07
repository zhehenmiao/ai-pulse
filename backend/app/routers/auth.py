from typing import Annotated

from fastapi import APIRouter, Body, HTTPException, Request
from sqlalchemy import select

from ..models import User
from ..schemas import AuthResponse, GuestAuthRequest, LoginRequest, RegisterRequest
from ..security import Db, WriteDb, auth_response, hash_password, unauthorized, user_from_token, verify_password

router = APIRouter(prefix="/auth", tags=["Auth"])


@router.post("/guest")
def guest(
    request: Request,
    db: WriteDb,
    payload: Annotated[GuestAuthRequest, Body(default_factory=GuestAuthRequest)],
) -> AuthResponse:
    device_id = payload.device_id or None
    user = None
    if device_id is not None:
        user = db.scalar(select(User).where(User.device_id == device_id, User.is_guest.is_(True)))
    if user is None:
        user = User(device_id=device_id, nickname=payload.nickname if payload.nickname is not None else "访客")
        db.add(user)
    elif payload.nickname is not None:
        user.nickname = payload.nickname
    db.flush()
    return auth_response(user, request.app.state.signing_key)


@router.post("/register")
def register(request: Request, payload: RegisterRequest, db: WriteDb) -> AuthResponse:
    key = request.app.state.signing_key
    if payload.upgrade_guest_token is None:
        user = User()
    else:
        user = user_from_token(db, payload.upgrade_guest_token, key)
        if not user.is_guest:
            raise unauthorized("A guest access token is required to upgrade")

    email = payload.email.casefold()
    if db.scalar(select(User.id).where(User.email == email)) is not None:
        raise HTTPException(409, "Email is already registered")
    user.email = email
    user.nickname = payload.nickname
    user.password_hash = hash_password(payload.password)
    user.is_guest = False
    user.device_id = None
    db.add(user)
    db.flush()
    return auth_response(user, key)


@router.post("/login")
def login(request: Request, payload: LoginRequest, db: Db) -> AuthResponse:
    user = db.scalar(select(User).where(User.email == payload.email.casefold()))
    if not verify_password(payload.password, user.password_hash if user is not None else None):
        raise unauthorized("Invalid email or password")
    return auth_response(user, request.app.state.signing_key)
