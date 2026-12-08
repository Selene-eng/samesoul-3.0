"""Run the backend suite against temporary state, with paid integrations disabled."""
import os
from pathlib import Path
import sys
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'server'))


def main():
    with TemporaryDirectory(prefix='samesoul-offline-tests-') as directory:
        temporary = Path(directory)
        os.environ['DATABASE_URL'] = 'sqlite:///' + str(temporary / 'test.db')
        from app.core.config import settings
        for name in type(settings).model_fields:
            if 'api_key' in name or name in {'feishu_app_secret', 'legacy_voice_token'}:
                setattr(settings, name, '')
        settings.ollama_enabled = False
        settings.aliyun_mcp_enabled = False
        settings.aliyun_amap_enabled = False
        settings.cloud_pc_enabled = False
        settings.feishu_private_dir = str(temporary / 'oauth')
        settings.cloud_pc_store_dir = str(temporary / 'cloud-pc')
        settings.personal_asset_store_dir = str(temporary / 'private-assets')
        settings.agent_skills_dir = str(ROOT / 'server' / 'skills')
        import pytest
        # Existing tests use project-relative pytest configuration and skill fixtures.
        os.chdir(ROOT / 'server')
        return pytest.main(sys.argv[1:] or ['-q'])


if __name__ == '__main__':
    raise SystemExit(main())
