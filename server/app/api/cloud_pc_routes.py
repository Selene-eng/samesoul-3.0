from typing import Literal
from urllib.parse import urlparse
from fastapi import APIRouter, Depends, HTTPException, Request
from fastapi.responses import FileResponse, HTMLResponse
from pydantic import BaseModel, Field
from app.services.cloud_pc import cloud_pc


def require_local(request: Request):
    # 工程尚无多用户鉴权，任务执行与文件仅向本机页面开放。
    origin = request.headers.get('origin')
    if (not request.client or request.client.host not in {'127.0.0.1', '::1', 'testclient'}
            or request.url.hostname not in {'127.0.0.1', 'localhost', 'testserver'}
            or (origin and urlparse(origin).hostname not in {'127.0.0.1', 'localhost'})):
        raise HTTPException(403, '云电脑任务仅允许本机 Samesoul 页面访问')


router = APIRouter(prefix='/v1/cloud-pc', tags=['cloud-pc'], dependencies=[Depends(require_local)])


class CloudPcTaskRequest(BaseModel):
    task_kind: Literal['comparison_table', 'gold_research_doc', 'snake_web_game', 'flight_hotel_plan', 'python_script']
    topic: str = Field(min_length=1, max_length=4000)
    session_id: str = Field(default='main', min_length=1, max_length=64)
    python_code: str = Field(default='', max_length=24000)


@router.get('/status')
def status():
    return cloud_pc.status(refresh=True)


@router.post('/tasks', status_code=202)
def create_task(body: CloudPcTaskRequest):
    try:
        return cloud_pc.submit(**body.model_dump())
    except ValueError as error:
        raise HTTPException(422, str(error)) from None
    except RuntimeError as error:
        raise HTTPException(503, str(error)) from None


@router.get('/tasks')
def list_tasks(session_id: str = 'main'):
    return {'tasks': cloud_pc.list(session_id)}


@router.get('/tasks/{task_id}')
def task_detail(task_id: str):
    task = cloud_pc.get(task_id)
    if task is None:
        raise HTTPException(404, '任务不存在')
    return task


@router.post('/tasks/{task_id}/cancel')
def cancel_task(task_id: str):
    task = cloud_pc.cancel(task_id)
    if task is None:
        raise HTTPException(404, '任务不存在')
    return task


@router.get('/tasks/{task_id}/artifacts/{name}')
def download_artifact(task_id: str, name: str):
    path = cloud_pc.artifact_path(task_id, name)
    if path is None:
        raise HTTPException(404, '文件不存在或任务尚未完成')
    return FileResponse(path, filename=name, headers={'X-Content-Type-Options': 'nosniff', 'Cache-Control': 'no-store'})


@router.get('/tasks/{task_id}/preview/{name}', response_class=HTMLResponse)
def preview_artifact(task_id: str, name: str):
    path = cloud_pc.artifact_path(task_id, name)
    if path is None or path.suffix != '.html':
        raise HTTPException(404, '网页产物不存在')
    # HTML 永远在无同源权限的 sandbox 内执行，不能访问应用 Cookie/API 或外部网络。
    return HTMLResponse(path.read_text(encoding='utf-8'), headers={
        'Content-Security-Policy': "sandbox allow-scripts; default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; img-src data:; connect-src 'none'; form-action 'none'; base-uri 'none'",
        'X-Content-Type-Options': 'nosniff', 'Cache-Control': 'no-store', 'Referrer-Policy': 'no-referrer',
    })
