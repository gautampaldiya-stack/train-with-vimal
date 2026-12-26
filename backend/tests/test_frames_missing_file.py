"""A library video whose file is missing on disk gives no frames instead of a 500 (PC test 26 Dec)."""
import pytest

from apps.content.models import ContentItem
from apps.training.frames import _source, first_frame, video_frames


@pytest.mark.django_db
def test_missing_video_file_gives_no_frames():
    item = ContentItem.objects.create(kind="video", title="Gone", file="content/missing-video.mp4", duration_seconds=30)
    with _source(item) as src:
        assert src is None
    assert first_frame(item) is None
    assert all(f["url"] is None for f in video_frames(item))
