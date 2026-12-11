from pathlib import Path
from typing import Annotated

from fastapi import APIRouter, Header, HTTPException
from fastapi.responses import FileResponse, JSONResponse
from pydantic import BaseModel, ConfigDict, Field

from app.services import guest_agent


router = APIRouter(prefix='/guest', include_in_schema=False)
_ASSETS = Path(__file__).parent / 'guest_web'
_TOKEN = r'^[A-Za-z0-9_-]{43}$'


class GuestInput(BaseModel):
    model_config = ConfigDict(extra='forbid', str_strip_whitespace=True)


class OpenSession(GuestInput):
    invite_token: str = Field(pattern=_TOKEN)


class Message(GuestInput):
    text: str = Field(min_length=1, max_length=1500)


@router.get('/')
def page():
    return FileResponse(_ASSETS / 'index.html', media_type='text/html')


@router.get('/app.js')
def script():
    return FileResponse(_ASSETS / 'app.js', media_type='application/javascript')


@router.post('/sessions')
def new_session(body: OpenSession):
    return JSONResponse(guest_agent.open_guest_session(body.invite_token))


@router.post('/turn')
def turn(body: Message, token: Annotated[str | None, Header(alias='X-Guest-Session', pattern=_TOKEN)] = None):
    if not token:
        raise HTTPException(401, '请先打开有效邀请。')
    return {'reply_text': guest_agent.guest_turn(token, body.text)}
