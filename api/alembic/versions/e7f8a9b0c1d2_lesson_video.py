"""lesson video and description

Revision ID: e7f8a9b0c1d2
Revises: d5e6f7a8b9c0
Create Date: 2026-12-04 03:10:00.000000

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


revision: str = 'e7f8a9b0c1d2'
down_revision: Union[str, None] = 'd5e6f7a8b9c0'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.add_column('lessons', sa.Column('description', sa.Text(), nullable=False, server_default=sa.text("''")))
    op.add_column('lessons', sa.Column('video_url', sa.String(length=1000), nullable=True))


def downgrade() -> None:
    op.drop_column('lessons', 'video_url')
    op.drop_column('lessons', 'description')
