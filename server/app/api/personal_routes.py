"""Durable local personal features, pending account-scoped authentication migration."""
from __future__ import annotations
import os
from datetime import date, timezone
from typing import Literal
from urllib.parse import urlsplit
from uuid import uuid4
from fastapi import APIRouter, Depends, HTTPException, Query, Request
from fastapi.responses import FileResponse
from pydantic import BaseModel, ConfigDict, Field, field_validator
from sqlalchemy import func, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session
from app.core.database import get_db
from app.models.entities import MemoryNoteRecord, UserProfile
from app.models.personal import MemoryPresentation, PersonalAlbum, PersonalAsset, PersonalPhotoDetails, PersonalSettings
from app.services import legacy_voice
from app.services.personal_features import MAX_ASSET_BYTES, asset_directory, decode_asset, digest, preferences, wake_match


def require_local(request: Request):
    local_hosts = {'127.0.0.1', 'localhost', '::1', 'testserver'}
    if not request.client or request.client.host not in {'127.0.0.1', '::1', 'testclient'} or request.url.hostname not in local_hosts:
        raise HTTPException(403, '个人功能当前仅支持本机访问，账号隔离接入后开放远程使用')
    origin = request.headers.get('origin')
    if origin:
        parsed = urlsplit(origin)
        if parsed.scheme not in {'http', 'https'} or parsed.hostname not in local_hosts - {'testserver'}:
            raise HTTPException(403, '请从本机 Samesoul 页面使用个人功能')


router = APIRouter(prefix='/v1/personal', tags=['personal'], dependencies=[Depends(require_local)])


class Input(BaseModel):
    model_config = ConfigDict(extra='forbid', str_strip_whitespace=True)


class PreferencesUpdate(Input):
    memory_enabled: bool | None = None
    history_enabled: bool | None = None
    wake_enabled: bool | None = None
    wake_word: str | None = Field(default=None, min_length=2, max_length=80)

    @field_validator('wake_word')
    @classmethod
    def meaningful_wake_word(cls, value):
        if value is not None and not any(c.isalnum() for c in value):
            raise ValueError('请填写包含文字的唤醒词')
        return value


class AlbumInput(Input):
    title: str = Field(min_length=1, max_length=200)
    note: str = Field(default='', max_length=5000)


class UploadInput(Input):
    request_id: str = Field(pattern=r'^[a-zA-Z0-9_-]{8,64}$')
    kind: Literal['photo', 'recording']
    album_id: str | None = Field(default=None, max_length=64)
    title: str = Field(min_length=1, max_length=200)
    note: str = Field(default='', max_length=5000)
    file_name: str = Field(min_length=1, max_length=240)
    content_base64: str = Field(min_length=1, max_length=(MAX_ASSET_BYTES + 2) // 3 * 4)
    category: str = Field(default='未分类', min_length=1, max_length=40)
    occurred_on: date | None = None


class AssetUpdate(Input):
    title: str | None = Field(default=None, min_length=1, max_length=200)
    note: str | None = Field(default=None, max_length=5000)
    pinned: bool | None = None
    transcript: str | None = Field(default=None, max_length=100000)
    category: str | None = Field(default=None, min_length=1, max_length=40)
    occurred_on: date | None = None
    album_id: str | None = Field(default=None, min_length=1, max_length=64)


class PhotoBatch(Input):
    ids: list[str] = Field(min_length=1, max_length=100)
    category: str | None = Field(default=None, min_length=1, max_length=40)
    album_id: str | None = Field(default=None, min_length=1, max_length=64)


class WakeInput(Input):
    transcript: str = Field(min_length=1, max_length=4000)


class PinInput(Input):
    pinned: bool


class MemoryBatch(Input):
    ids: list[str] = Field(min_length=1, max_length=100)


class SpeakerNameInput(Input):
    name: str = Field(min_length=1, max_length=80)


class RememberInput(Input):
    confirmed: bool
    content: str = Field(min_length=1, max_length=4000)


class SpeakerInput(Input):
    content_base64: str = Field(min_length=1, max_length=2796204)
    name: str = Field(default='', max_length=80)
    relationship: str = Field(default='', max_length=80)
    consent: bool = False
    request_id: str = Field(default_factory=lambda: uuid4().hex, pattern=r'^[a-zA-Z0-9_-]{8,64}$')


@router.get('/settings')
def get_settings(db: Session = Depends(get_db)):
    return preferences(db)


@router.post('/settings')
def save_settings(body: PreferencesUpdate, db: Session = Depends(get_db)):
    row = db.get(PersonalSettings, 'default_user')
    if row is None:
        row = PersonalSettings(id='default_user')
        db.add(row)
    for key, value in body.model_dump(exclude_none=True).items():
        setattr(row, key, value)
    db.commit()
    return preferences(db)


@router.post('/wake/check')
def check_wake(body: WakeInput, db: Session = Depends(get_db)):
    prefs = preferences(db)
    matched = wake_match(body.transcript, prefs['wake_word']) if prefs['wake_enabled'] else {'matched': False, 'question': ''}
    return {**matched, 'mode': 'transcript_only', 'hardware_listening': False}


@router.get('/memories')
def memories(q: str = Query(default='', max_length=200), offset: int = Query(default=0, ge=0), limit: int = Query(default=50, ge=1, le=100), db: Session = Depends(get_db)):
    criteria = [MemoryNoteRecord.tense != '过去']
    if q.strip():
        criteria.append(MemoryNoteRecord.title.contains(q.strip(), autoescape=True) | MemoryNoteRecord.content.contains(q.strip(), autoescape=True))
    total = db.scalar(select(func.count()).select_from(MemoryNoteRecord).where(*criteria))
    rows = db.scalars(select(MemoryNoteRecord).outerjoin(MemoryPresentation, MemoryPresentation.note_id == MemoryNoteRecord.id).where(*criteria).order_by(func.coalesce(MemoryPresentation.pinned, False).desc(), MemoryNoteRecord.updated_at.desc(), MemoryNoteRecord.id).offset(offset).limit(limit)).all()
    pinned_ids = set(db.scalars(select(MemoryPresentation.note_id).where(MemoryPresentation.pinned.is_(True))).all())
    return {'total': total, 'items': [{'id': n.id, 'title': n.title, 'content': n.content, 'origin_hint': n.origin_hint, 'pinned': n.id in pinned_ids} for n in rows]}


@router.post('/memories/{note_id}/pin')
def pin_memory(note_id: str, body: PinInput, db: Session = Depends(get_db)):
    note = db.get(MemoryNoteRecord, note_id)
    if note is None or note.tense == '过去':
        raise HTTPException(404, '记忆不存在或已删除')
    row = db.get(MemoryPresentation, note_id)
    if row is None:
        row = MemoryPresentation(note_id=note_id)
        db.add(row)
    row.pinned = body.pinned
    db.commit()
    return {'id': note_id, 'pinned': row.pinned}


@router.post('/memories/archive')
def archive_memories(body: MemoryBatch, db: Session = Depends(get_db)):
    rows = db.scalars(select(MemoryNoteRecord).where(MemoryNoteRecord.id.in_(set(body.ids)), MemoryNoteRecord.tense != '过去')).all()
    from app.services.memory_rag import sanitize_wiki_about
    profile = db.get(UserProfile, 'default_user')
    for row in rows:
        if profile:
            profile.wiki_about = sanitize_wiki_about(profile.wiki_about, remove_keyword=row.content)
        row.tense = '过去'
        row.scope_lock = '🔒 已归档历史'
    db.commit()
    return {'archived': len(rows)}


def album_json(row, db):
    count = db.scalar(select(func.count()).select_from(PersonalAsset).where(PersonalAsset.album_id == row.id))
    return {'id': row.id, 'title': row.title, 'note': row.note, 'photo_count': count, 'created_at': row.created_at.isoformat()}


@router.get('/albums')
def albums(db: Session = Depends(get_db)):
    return {'items': [album_json(row, db) for row in db.scalars(select(PersonalAlbum).order_by(PersonalAlbum.created_at.desc())).all()]}


@router.post('/albums')
def create_album(body: AlbumInput, db: Session = Depends(get_db)):
    row = PersonalAlbum(id=uuid4().hex, **body.model_dump())
    db.add(row)
    db.commit()
    return album_json(row, db)


@router.post('/albums/{album_id}/update')
def update_album(album_id: str, body: AlbumInput, db: Session = Depends(get_db)):
    row = db.get(PersonalAlbum, album_id)
    if row is None:
        raise HTTPException(404, '相册不存在')
    row.title, row.note = body.title, body.note
    db.commit()
    return album_json(row, db)


def asset_json(row, details=None):
    created = row.created_at
    if created.tzinfo is None:
        created = created.replace(tzinfo=timezone.utc)
    occurred = details.occurred_on if details else None
    return {'id': row.id, 'kind': row.kind, 'album_id': row.album_id, 'title': row.title, 'note': row.note, 'file_name': row.file_name, 'media_type': row.media_type, 'byte_count': row.byte_count, 'pinned': row.pinned, 'transcript': row.transcript, 'transcript_source': row.transcript_source, 'memory_note_id': row.memory_note_id, 'process_status': 'transcribed' if row.transcript else 'saved', 'index_status': 'not_indexed', 'file_url': f'/v1/personal/assets/{row.id}/file', 'created_at': created.isoformat(), 'category': details.category if details else '未分类', 'occurred_on': occurred.isoformat() if occurred else None, 'timeline_date': (occurred or created.date()).isoformat(), 'date_source': 'manual' if occurred else 'uploaded'}


@router.get('/assets')
def list_assets(kind: Literal['photo', 'recording'], album_id: str | None = None, q: str = Query(default='', max_length=200), category: str | None = Query(default=None, min_length=1, max_length=40), date_from: date | None = None, date_to: date | None = None, sort: Literal['recent', 'timeline'] = 'recent', offset: int = Query(default=0, ge=0), limit: int = Query(default=50, ge=1, le=100), db: Session = Depends(get_db)):
    if date_from and date_to and date_from > date_to:
        raise HTTPException(422, '开始日期不能晚于结束日期')
    if kind != 'photo' and (category is not None or date_from is not None or date_to is not None):
        raise HTTPException(422, '分类和日期筛选仅用于照片')
    criteria = [PersonalAsset.kind == kind]
    if album_id is not None:
        criteria.append(PersonalAsset.album_id == album_id)
    if q.strip():
        criteria.append(PersonalAsset.title.contains(q.strip(), autoescape=True) | PersonalAsset.note.contains(q.strip(), autoescape=True) | PersonalAsset.transcript.contains(q.strip(), autoescape=True))
    day = func.coalesce(PersonalPhotoDetails.occurred_on, func.date(PersonalAsset.created_at))
    category_value = func.coalesce(PersonalPhotoDetails.category, '未分类')
    if date_from:
        criteria.append(day >= date_from)
    if date_to:
        criteria.append(day <= date_to)
    joined = select(PersonalAsset, PersonalPhotoDetails).outerjoin(PersonalPhotoDetails, PersonalPhotoDetails.asset_id == PersonalAsset.id)
    # Facets describe the current search/album/date window, before a category is selected.
    categories = []
    if kind == 'photo':
        facets = db.execute(select(category_value, func.count()).select_from(PersonalAsset).outerjoin(PersonalPhotoDetails, PersonalPhotoDetails.asset_id == PersonalAsset.id).where(*criteria).group_by(category_value).order_by(category_value)).all()
        categories = [{'name': name, 'count': count} for name, count in facets]
    if category is not None:
        criteria.append(category_value == category.strip())
    total = db.scalar(select(func.count()).select_from(joined.where(*criteria).subquery()))
    ordering = [day.desc(), PersonalAsset.created_at.desc(), PersonalAsset.id] if sort == 'timeline' else [PersonalAsset.pinned.desc(), PersonalAsset.created_at.desc(), PersonalAsset.id]
    rows = db.execute(joined.where(*criteria).order_by(*ordering).offset(offset).limit(limit)).all()
    next_offset = offset + len(rows)
    return {'total': total, 'items': [asset_json(row, details) for row, details in rows], 'categories': categories, 'has_more': next_offset < total, 'next_offset': next_offset if next_offset < total else None}


@router.post('/assets/organize')
def organize_photos(body: PhotoBatch, db: Session = Depends(get_db)):
    if body.category is None and body.album_id is None:
        raise HTTPException(422, '请选择分类或目标相册')
    if body.album_id is not None and db.get(PersonalAlbum, body.album_id) is None:
        raise HTTPException(404, '目标相册不存在')
    ids = set(body.ids)
    rows = db.scalars(select(PersonalAsset).where(PersonalAsset.id.in_(ids))).all()
    if len(rows) != len(ids):
        raise HTTPException(404, '部分照片已删除，请刷新后重试')
    if any(row.kind != 'photo' for row in rows):
        raise HTTPException(422, '只能整理照片')
    for row in rows:
        if body.category is not None:
            details = db.get(PersonalPhotoDetails, row.id)
            if details is None:
                details = PersonalPhotoDetails(asset_id=row.id)
                db.add(details)
            details.category = body.category
        if body.album_id is not None:
            row.album_id = body.album_id
    db.commit()
    return {'updated': len(rows)}


@router.post('/assets')
def upload_asset(body: UploadInput, db: Session = Depends(get_db)):
    if body.kind == 'photo' and not db.get(PersonalAlbum, body.album_id):
        raise HTTPException(404, '请先创建或选择相册')
    if body.kind == 'recording' and body.album_id is not None:
        raise HTTPException(422, '录音手记不属于照片相册')
    try:
        raw, media_type = decode_asset(body.content_base64, body.kind)
    except ValueError as error:
        raise HTTPException(422, str(error)) from None
    if body.kind == 'recording' and (body.category != '未分类' or body.occurred_on is not None):
        raise HTTPException(422, '分类和日期仅用于照片')
    signature = digest(raw)

    def existing_result(row):
        if row.sha256 != signature or row.kind != body.kind or row.album_id != body.album_id:
            raise HTTPException(409, '该上传标识已用于其他文件，请重新选择文件')
        return asset_json(row, db.get(PersonalPhotoDetails, row.id))

    existing = db.scalar(select(PersonalAsset).where(PersonalAsset.request_id == body.request_id))
    if existing:
        return existing_result(existing)
    row = PersonalAsset(id=uuid4().hex, kind=body.kind, album_id=body.album_id, title=body.title, note=body.note, file_name=body.file_name.replace('\\', '/').rsplit('/', 1)[-1], media_type=media_type, byte_count=len(raw), sha256=signature, request_id=body.request_id)
    path = asset_directory() / row.id
    try:
        with os.fdopen(os.open(path, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600), 'wb') as output:
            output.write(raw)
        db.add(row)
        if body.kind == 'photo':
            db.add(PersonalPhotoDetails(asset_id=row.id, category=body.category, occurred_on=body.occurred_on))
        db.commit()
    except IntegrityError:
        db.rollback()
        path.unlink(missing_ok=True)
        existing = db.scalar(select(PersonalAsset).where(PersonalAsset.request_id == body.request_id))
        if existing:
            return existing_result(existing)
        raise
    except Exception:
        db.rollback()
        path.unlink(missing_ok=True)
        raise
    return asset_json(row, db.get(PersonalPhotoDetails, row.id))


def get_asset(asset_id, db):
    row = db.get(PersonalAsset, asset_id)
    if row is None:
        raise HTTPException(404, '文件不存在或已删除')
    return row


@router.get('/assets/{asset_id}/file')
def asset_file(asset_id: str, db: Session = Depends(get_db)):
    row = get_asset(asset_id, db)
    path = asset_directory() / row.id
    if not path.is_file():
        raise HTTPException(404, '原文件暂不可用')
    return FileResponse(path, media_type=row.media_type, filename=row.file_name, content_disposition_type='inline', headers={'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff', 'Content-Security-Policy': "default-src 'none'; sandbox"})


@router.post('/assets/{asset_id}/update')
def update_asset(asset_id: str, body: AssetUpdate, db: Session = Depends(get_db)):
    row = get_asset(asset_id, db)
    if body.transcript is not None and row.kind != 'recording':
        raise HTTPException(422, '照片不支持录音转写字段')
    photo_fields = {'category', 'occurred_on', 'album_id'} & body.model_fields_set
    if photo_fields and row.kind != 'photo':
        raise HTTPException(422, '分类、日期和相册仅用于照片')
    if 'category' in photo_fields and body.category is None:
        raise HTTPException(422, '分类不能为空，请使用未分类')
    if 'album_id' in photo_fields and (not body.album_id or db.get(PersonalAlbum, body.album_id) is None):
        raise HTTPException(404, '目标相册不存在')
    for key, value in body.model_dump(exclude_none=True, exclude={'category', 'occurred_on'}).items():
        setattr(row, key, value)
    details = db.get(PersonalPhotoDetails, row.id)
    if photo_fields & {'category', 'occurred_on'}:
        if details is None:
            details = PersonalPhotoDetails(asset_id=row.id, category='未分类')
            db.add(details)
        if 'category' in photo_fields:
            details.category = body.category
        if 'occurred_on' in photo_fields:
            details.occurred_on = body.occurred_on
    if body.transcript is not None:
        row.transcript_source = 'manual' if body.transcript else 'none'
    db.commit()
    return asset_json(row, details)


@router.post('/assets/{asset_id}/remember')
def remember_asset(asset_id: str, body: RememberInput, db: Session = Depends(get_db)):
    row = get_asset(asset_id, db)
    if not body.confirmed or (row.kind == 'recording' and not row.transcript) or (row.kind == 'photo' and not row.note):
        raise HTTPException(422, '请先填写并核对照片说明或录音转写，再确认需要保存的记忆内容')
    if not preferences(db)['memory_enabled']:
        raise HTTPException(409, '记忆已关闭，请先开启记忆再保存')
    from app.services.memory_rag import compute_embeddings_batch
    note = db.get(MemoryNoteRecord, row.memory_note_id) if row.memory_note_id else None
    source = '记忆相册' if row.kind == 'photo' else '录音手记'
    origin = source + ':' + row.id
    if note is None:
        note = MemoryNoteRecord(id=uuid4().hex, folder_id='mf_photos' if row.kind == 'photo' else 'mf_recordings', folder_name=source, origin_hint=origin)
        db.add(note)
    note.title, note.content, note.tense = row.title, body.content, '现在'
    note.scope_lock = '🔒 仅个人主对话可读'
    from datetime import datetime, timezone
    note.updated_at = datetime.now(timezone.utc)
    vectors = compute_embeddings_batch([row.title + ' ' + body.content])
    if not preferences(db)['memory_enabled']:
        db.rollback()
        raise HTTPException(409, '记忆已关闭，本次内容未保存到记忆')
    import json
    note.embedding_json = json.dumps(vectors[0]) if vectors else None
    row.memory_note_id = note.id
    db.commit()
    return {'memory_note_id': note.id, 'saved': True}


def archive_source_memory(row, db):
    if row.memory_note_id:
        note = db.get(MemoryNoteRecord, row.memory_note_id)
        source = '记忆相册' if row.kind == 'photo' else '录音手记'
        if note and note.origin_hint == source + ':' + row.id:
            others = db.scalar(select(func.count()).select_from(PersonalAsset).where(PersonalAsset.memory_note_id == note.id, PersonalAsset.id != row.id))
            if not others:
                note.tense, note.scope_lock = '过去', '🔒 已归档历史'
                from app.services.memory_rag import sanitize_wiki_about
                profile = db.get(UserProfile, 'default_user')
                if profile:
                    profile.wiki_about = sanitize_wiki_about(profile.wiki_about, remove_keyword=note.content)


@router.post('/assets/{asset_id}/delete')
def delete_asset(asset_id: str, db: Session = Depends(get_db)):
    row = get_asset(asset_id, db)
    archive_source_memory(row, db)
    details = db.get(PersonalPhotoDetails, row.id)
    if details:
        db.delete(details)
    db.delete(row)
    db.commit()
    (asset_directory() / row.id).unlink(missing_ok=True)
    return {'deleted': True}


@router.post('/albums/{album_id}/delete')
def delete_album(album_id: str, db: Session = Depends(get_db)):
    row = db.get(PersonalAlbum, album_id)
    if row is None:
        raise HTTPException(404, '相册不存在')
    assets = db.scalars(select(PersonalAsset).where(PersonalAsset.album_id == album_id)).all()
    for item in assets:
        archive_source_memory(item, db)
        details = db.get(PersonalPhotoDetails, item.id)
        if details:
            db.delete(details)
        db.delete(item)
    db.delete(row)
    db.commit()
    for item in assets:
        (asset_directory() / item.id).unlink(missing_ok=True)
    return {'deleted': True, 'deleted_photos': len(assets)}


@router.post('/assets/{asset_id}/transcribe')
def transcribe_asset(asset_id: str, db: Session = Depends(get_db)):
    row = get_asset(asset_id, db)
    if row.kind != 'recording':
        raise HTTPException(422, '请选择录音手记')
    path = asset_directory() / row.id
    if not path.is_file():
        raise HTTPException(404, '录音原文件暂不可用')
    data = legacy_voice.request('POST', '/api/voice/transcribe', files={'audio': ('recording.wav', path.read_bytes(), 'audio/wav')})
    text = data.get('text') if isinstance(data, dict) else None
    if not isinstance(text, str) or not text.strip() or len(text) > 100000:
        raise HTTPException(502, '转写服务未返回有效文字，录音已保留')
    row.transcript, row.transcript_source = text.strip(), 'legacy_asr'
    db.commit()
    return asset_json(row)


@router.get('/speaker/status')
def speaker_status():
    if not legacy_voice.configured():
        return {'configured': False, 'ready': False, 'message': '尚未配置旧版语音服务和账号授权'}
    try:
        data = legacy_voice.request('GET', '/api/voice/speaker/status', params={'profile': 'true'})
    except HTTPException as error:
        return {'configured': True, 'ready': False, 'message': error.detail}
    # Preserve provider readiness rather than treating an HTTP 200 as model readiness.
    ready = isinstance(data, dict) and data.get('ready') is True
    return {'configured': True, 'ready': ready, 'provider_status': data, 'message': '语音服务已就绪' if ready else '声纹模型尚未就绪'}


@router.get('/speaker/profiles')
def speaker_profiles():
    data = legacy_voice.request('GET', '/api/voice/speaker/profiles')
    if not isinstance(data, list):
        raise HTTPException(502, '声纹档案响应异常')
    return {'items': data}


def speaker_audio(body):
    try:
        raw, _ = decode_asset(body.content_base64, 'recording')
    except ValueError as error:
        raise HTTPException(422, str(error)) from None
    if len(raw) > 2 * 1024 * 1024:
        raise HTTPException(422, '声纹样本须不超过 2 MB')
    return {'audio': ('speaker.wav', raw, 'audio/wav')}


@router.post('/speaker/profiles')
def enroll_speaker(body: SpeakerInput):
    if not body.consent or not body.name or not body.relationship:
        raise HTTPException(422, '请填写姓名、关系并确认已取得本人声纹登记授权')
    return legacy_voice.request('POST', '/api/voice/speaker/profiles', data={'name': body.name, 'relationship': body.relationship, 'consent': 'true', 'requestId': body.request_id}, files=speaker_audio(body))


@router.post('/speaker/identify')
def identify_speaker(body: SpeakerInput):
    data = legacy_voice.request('POST', '/api/voice/speaker/identify', files=speaker_audio(body))
    if not isinstance(data, dict):
        raise HTTPException(502, '声纹识别响应异常')
    return data


@router.post('/speaker/profiles/{profile_id}/delete')
def delete_speaker(profile_id: str):
    from urllib.parse import quote
    legacy_voice.request('DELETE', '/api/voice/speaker/profiles/' + quote(profile_id, safe=''))
    return {'deleted': True}


@router.post('/speaker/profiles/{profile_id}/rename')
def rename_speaker(profile_id: str, body: SpeakerNameInput):
    from urllib.parse import quote
    return legacy_voice.request('PUT', '/api/voice/speaker/profiles/' + quote(profile_id, safe='') + '/name', json={'name': body.name})


@router.post('/speaker/profiles/{profile_id}/sample')
def replace_speaker_sample(profile_id: str, body: SpeakerInput):
    if not body.consent:
        raise HTTPException(422, '请先确认已取得本人声纹重录授权')
    from urllib.parse import quote
    return legacy_voice.request('POST', '/api/voice/speaker/profiles/' + quote(profile_id, safe='') + '/sample', data={'consent': 'true'}, files=speaker_audio(body))
