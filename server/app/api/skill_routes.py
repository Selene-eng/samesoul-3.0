"""本机个人技能管理入口；创建成功后立即进入 Agent 运行时目录。"""
from fastapi import APIRouter, Depends, HTTPException, Request
from pydantic import BaseModel, Field, StrictBool

from app.services.skill_registry import SkillError, SkillRegistry


def local_access(request: Request):
    allowed = {'http://127.0.0.1:8766', 'http://localhost:8766',
               'http://127.0.0.1:8000', 'http://localhost:8000'}
    if (not request.client or request.client.host not in {'127.0.0.1', '::1', 'testclient'}
            or request.url.hostname not in {'localhost', '127.0.0.1', 'testserver'}
            or (request.headers.get('origin') and request.headers['origin'] not in allowed)):
        raise HTTPException(403, '个人技能管理仅允许本机 Samesoul 页面访问')


router = APIRouter(prefix='/v1/skills', tags=['skills'], dependencies=[Depends(local_access)])


class CreateSkillRequest(BaseModel):
    name: str = Field(min_length=1, max_length=80, pattern=r'^[a-z0-9][a-z0-9-]*$')
    title: str = Field(min_length=1, max_length=120)
    description: str = Field(min_length=1, max_length=2000)
    instructions: str = Field(min_length=1, max_length=55000)


class ImportSkillRequest(BaseModel):
    markdown: str = Field(min_length=1, max_length=60000)


class SkillStateRequest(BaseModel):
    authorized: StrictBool


def perform(action):
    try:
        return action(SkillRegistry())
    except SkillError as exc:
        raise HTTPException(exc.status_code, str(exc)) from None
    except OSError:
        raise HTTPException(503, '技能保存失败，请检查服务端存储空间和目录权限') from None


@router.get('')
def list_skills():
    return perform(lambda r: {'skills': r.catalog()})


@router.post('', status_code=201)
def create_skill(req: CreateSkillRequest):
    return perform(lambda r: r.create(req.name, req.title, req.description, req.instructions))


@router.post('/import', status_code=201)
def import_skill(req: ImportSkillRequest):
    return perform(lambda r: r.import_markdown(req.markdown))


@router.get('/{name}')
def skill_detail(name: str):
    return perform(lambda r: r.detail(name))


@router.post('/{name}/state')
def skill_state(name: str, req: SkillStateRequest):
    return perform(lambda r: {'skill': r.set_authorized(name, req.authorized)})
