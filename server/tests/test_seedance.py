import pytest
from app.services.seedance_validator import SeedanceValidationError, normalize_seedance_payload


def test_t2v_payload_normalization() -> None:
    payload, mode = normalize_seedance_payload(
        model="doubao-seedance-2-5-260628",
        prompt='小猫对着镜头打哈欠说："早安"',
        ratio="9:16",
        resolution="720p",
        duration=5,
        generate_audio=True,
    )
    assert mode == "t2v"
    assert payload["ratio"] == "9:16"
    assert payload["resolution"] == "720p"
    assert payload["duration"] == 5
    assert payload["generate_audio"] is True
    assert payload["output_format"] == "mp4"
    assert payload["content"] == [{"type": "text", "text": '小猫对着镜头打哈欠说："早安"'}]


def test_seedance25_i2v_forces_adaptive_ratio() -> None:
    payload, mode = normalize_seedance_payload(
        model="doubao-seedance-2-5-260628",
        prompt="镜头缓缓拉远",
        first_frame_url="https://example.com/first.png",
        last_frame_url="https://example.com/last.png",
        ratio="16:9",  # Seedance 2.5 首尾帧仅支持 adaptive，校验器应自动修正
    )
    assert mode == "i2v_first_last"
    assert payload["ratio"] == "adaptive"
    roles = [c.get("role") for c in payload["content"] if c["type"] == "image_url"]
    assert roles == ["first_frame", "last_frame"]


def test_seedance25_edit_forces_adaptive_and_minus_one_duration() -> None:
    payload, mode = normalize_seedance_payload(
        model="doubao-seedance-2-5-260628",
        prompt="视频编辑：删除背景路人",
        reference_videos=["https://example.com/input.mp4"],
        omni_reference_task_type="edit",
        ratio="16:9",
        duration=10,
    )
    assert mode == "edit"
    assert payload["omni_reference_task_type"] == "edit"
    assert payload["ratio"] == "adaptive"
    assert payload["duration"] == -1


def test_draft_mode_forces_480p_and_promote_draft_uses_draft_task() -> None:
    draft_payload, draft_mode = normalize_seedance_payload(
        model="doubao-seedance-2-5-260628",
        prompt="赛博霓虹街道慢镜头",
        resolution="1080p",
        draft=True,
    )
    assert draft_mode == "draft"
    assert draft_payload["draft"] is True
    assert draft_payload["resolution"] == "480p"

    promo_payload, promo_mode = normalize_seedance_payload(
        model="doubao-seedance-2-5-260628",
        draft_task_id="cgt-20261203-demo",
        resolution="1080p",
    )
    assert promo_mode == "draft_promote"
    assert promo_payload["resolution"] == "1080p"
    assert promo_payload["content"] == [{"type": "draft_task", "draft_task": {"id": "cgt-20261203-demo"}}]


def test_reject_mixed_first_frame_and_reference_image() -> None:
    with pytest.raises(SeedanceValidationError):
        normalize_seedance_payload(
            model="doubao-seedance-2-5-260628",
            prompt="冲突测试",
            first_frame_url="https://example.com/f.png",
            reference_images=["https://example.com/ref.png"],
        )
