from typing import Literal
import re

from fastapi import APIRouter, Request
from pydantic import BaseModel, ConfigDict, Field

from app.services import guest_agent


router = APIRouter(prefix='/v1/privacy', tags=['privacy'])
_LOOPBACK = {'127.0.0.1', '::1', 'localhost'}
LOCAL_ORIGIN_REGEX = r'https?://(?:127\.0\.0\.1|localhost|\[::1\])(?::[0-9]+)?$'


def private_request(request: Request) -> bool:
    if not request.client:
        return False
    test_client = request.client.host == 'testclient' and request.url.hostname == 'testserver'
    if not test_client and (request.client.host not in {'127.0.0.1', '::1'} or request.url.hostname not in _LOOPBACK):
        return False
    if any(header == 'forwarded' or header.startswith('x-forwarded-') for header in request.headers):
        return False
    origin = request.headers.get('origin')
    if request.headers.get('sec-fetch-site') == 'cross-site':
        return (
            not origin and request.method == 'GET'
            and request.url.path == '/v1/connectors/cld_lark/callback'
            and request.headers.get('sec-fetch-mode') == 'navigate'
            and request.headers.get('sec-fetch-dest') == 'document'
        )
    return not origin or re.fullmatch(LOCAL_ORIGIN_REGEX, origin) is not None


class PrivateInput(BaseModel):
    model_config = ConfigDict(extra='forbid', str_strip_whitespace=True)


class InviteInput(PrivateInput):
    hours: Literal[1, 24, 168] = 24


class InviteRef(PrivateInput):
    id: str = Field(pattern=r'^[a-f0-9]{32}$')


class TemporaryMessage(PrivateInput):
    role: Literal['user', 'assistant']
    content: str = Field(min_length=1, max_length=3000)


class TemporaryTurn(PrivateInput):
    text: str = Field(min_length=1, max_length=1500)
    history: list[TemporaryMessage] = Field(default_factory=list, max_length=10)


@router.post('/invites')
def create_invite(body: InviteInput):
    return guest_agent.create_invite(body.hours)


@router.get('/invites')
def list_invites():
    return {'invites': guest_agent.list_invites()}


@router.post('/invites/revoke')
def revoke_invite(body: InviteRef):
    guest_agent.revoke_invite(body.id)
    return {'revoked': True}


@router.post('/temporary/turn')
def temporary_turn(body: TemporaryTurn):
    messages = [entry.model_dump() for entry in body.history]
    messages.append({'role': 'user', 'content': body.text})
    return {'reply_text': guest_agent.complete_isolated_chat(guest_agent.TEMPORARY_PROMPT, messages)}
