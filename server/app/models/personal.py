"""Local personal features; no fabricated family identities or biometric results."""
from datetime import date, datetime, timezone
from sqlalchemy import Boolean, Date, DateTime, Integer, String, Text
from sqlalchemy.orm import Mapped, mapped_column
from app.core.database import Base


def now():
    return datetime.now(timezone.utc)


class PersonalSettings(Base):
    __tablename__ = 'personal_settings'
    id: Mapped[str] = mapped_column(String(64), primary_key=True, default='default_user')
    memory_enabled: Mapped[bool] = mapped_column(Boolean, default=True)
    history_enabled: Mapped[bool] = mapped_column(Boolean, default=True)
    wake_enabled: Mapped[bool] = mapped_column(Boolean, default=False)
    wake_word: Mapped[str] = mapped_column(String(80), default='Hi，samesoul')


class MemoryPresentation(Base):
    __tablename__ = 'memory_presentation'
    note_id: Mapped[str] = mapped_column(String(64), primary_key=True)
    pinned: Mapped[bool] = mapped_column(Boolean, default=False)


class PersonalAlbum(Base):
    __tablename__ = 'personal_albums'
    id: Mapped[str] = mapped_column(String(64), primary_key=True)
    title: Mapped[str] = mapped_column(String(200))
    note: Mapped[str] = mapped_column(Text, default='')
    created_at: Mapped[datetime] = mapped_column(DateTime, default=now)


class PersonalAsset(Base):
    __tablename__ = 'personal_assets'
    id: Mapped[str] = mapped_column(String(64), primary_key=True)
    kind: Mapped[str] = mapped_column(String(16))
    album_id: Mapped[str | None] = mapped_column(String(64), nullable=True, index=True)
    title: Mapped[str] = mapped_column(String(200))
    note: Mapped[str] = mapped_column(Text, default='')
    file_name: Mapped[str] = mapped_column(String(240))
    media_type: Mapped[str] = mapped_column(String(80))
    byte_count: Mapped[int] = mapped_column(Integer)
    sha256: Mapped[str] = mapped_column(String(64))
    request_id: Mapped[str] = mapped_column(String(64), unique=True)
    pinned: Mapped[bool] = mapped_column(Boolean, default=False)
    memory_note_id: Mapped[str | None] = mapped_column(String(64), nullable=True)
    transcript: Mapped[str] = mapped_column(Text, default='')
    transcript_source: Mapped[str] = mapped_column(String(24), default='none')
    created_at: Mapped[datetime] = mapped_column(DateTime, default=now)


class PersonalPhotoDetails(Base):
    # Separate table keeps existing personal asset databases compatible with create_all.
    __tablename__ = 'personal_photo_details'
    asset_id: Mapped[str] = mapped_column(String(64), primary_key=True)
    category: Mapped[str] = mapped_column(String(40), default='未分类', index=True)
    occurred_on: Mapped[date | None] = mapped_column(Date, nullable=True, index=True)
