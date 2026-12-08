from __future__ import annotations
import base64
import binascii
import hashlib
import io
import re
import wave
from pathlib import Path
from sqlalchemy import select
from sqlalchemy.orm import Session
from app.core.config import settings
from app.models.personal import PersonalSettings

MAX_ASSET_BYTES = 20 * 1024 * 1024


def preferences(db: Session) -> dict:
    row = db.scalar(select(PersonalSettings).where(PersonalSettings.id == 'default_user').execution_options(populate_existing=True))
    return {
        'memory_enabled': row.memory_enabled if row else True,
        'history_enabled': row.history_enabled if row else True,
        'wake_enabled': row.wake_enabled if row else False,
        'wake_word': row.wake_word if row else 'Hi，samesoul',
    }


def memory_enabled(db: Session) -> bool:
    return preferences(db)['memory_enabled']


def asset_directory() -> Path:
    path = Path(settings.personal_asset_store_dir).expanduser().resolve()
    path.mkdir(parents=True, exist_ok=True, mode=0o700)
    return path


def decode_asset(encoded: str, kind: str) -> tuple[bytes, str]:
    # Recognize supported binary headers, never trust MIME supplied by a browser.
    if len(encoded) > (MAX_ASSET_BYTES + 2) // 3 * 4:
        raise ValueError('单个文件暂支持 20 MB 以内')
    try:
        raw = base64.b64decode(encoded, validate=True)
    except (ValueError, binascii.Error):
        raise ValueError('文件内容无效，请重新选择文件') from None
    if not raw or len(raw) > MAX_ASSET_BYTES:
        raise ValueError('文件为空或超过 20 MB')
    if kind == 'photo':
        # Pillow fully parses the file; truncated/header-only images are rejected.
        from PIL import Image, UnidentifiedImageError
        try:
            with Image.open(io.BytesIO(raw)) as image:
                fmt = image.format
                if image.width * image.height > 40_000_000:
                    raise ValueError('照片尺寸过大')
                image.verify()
        except (UnidentifiedImageError, OSError, SyntaxError, Image.DecompressionBombError):
            raise ValueError('照片无法读取，请选择完整的 JPG、PNG 或 WebP') from None
        media = {'JPEG': 'image/jpeg', 'PNG': 'image/png', 'WEBP': 'image/webp'}.get(fmt)
        if media:
            return raw, media
        raise ValueError('照片暂支持 JPG、PNG、WebP')
    # This first alignment batch supports PCM WAV. Other containers require a decoder.
    try:
        with wave.open(io.BytesIO(raw), 'rb') as audio:
            if audio.getcomptype() != 'NONE' or audio.getnframes() == 0:
                raise ValueError('请选择非空 PCM WAV 录音')
            expected = audio.getnframes() * audio.getnchannels() * audio.getsampwidth()
            if len(audio.readframes(audio.getnframes())) != expected:
                raise ValueError('录音文件不完整')
    except (wave.Error, EOFError):
        raise ValueError('录音暂支持 PCM WAV 文件') from None
    return raw, 'audio/wav'


def wake_match(text: str, word: str) -> dict:
    # Match only a leading wake phrase, preserving the original following question.
    # A mention of a wake word in the middle of a sentence must not trigger a wake.
    def normalized(value):
        return ''.join(c.casefold() for c in value if c.isalnum())
    target = normalized(word)
    consumed = ''
    end = 0
    for index, char in enumerate(text):
        if char.isalnum():
            consumed += char.casefold()
        if consumed == target:
            end = index + 1
            break
        if not target.startswith(consumed):
            break
    if not end or not target:
        return {'matched': False, 'question': ''}
    if text[end:end + 1].isascii() and text[end:end + 1].isalnum() and word[-1:].isascii():
        return {'matched': False, 'question': ''}
    return {'matched': True, 'question': re.sub(r'^[\s,，。!！?？:：、]+', '', text[end:]).strip()}


def digest(raw: bytes) -> str:
    return hashlib.sha256(raw).hexdigest()
