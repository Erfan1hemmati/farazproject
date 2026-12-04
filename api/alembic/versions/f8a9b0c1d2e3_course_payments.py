"""course prices and zarinpal payments

Revision ID: f8a9b0c1d2e3
Revises: e7f8a9b0c1d2
Create Date: 2026-12-04 04:00:00.000000

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


revision: str = 'f8a9b0c1d2e3'
down_revision: Union[str, None] = 'e7f8a9b0c1d2'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.add_column(
        'courses',
        sa.Column('price_toman', sa.Integer(), nullable=False, server_default='0'),
    )
    op.create_table(
        'course_payments',
        sa.Column('id', sa.String(length=36), nullable=False),
        sa.Column('user_id', sa.String(length=36), nullable=False),
        sa.Column('course_id', sa.String(length=36), nullable=False),
        sa.Column('amount_rial', sa.Integer(), nullable=False),
        sa.Column('authority', sa.String(length=120), nullable=True),
        sa.Column('ref_id', sa.String(length=120), nullable=True),
        sa.Column('status', sa.String(length=20), nullable=False, server_default='pending'),
        sa.Column('gateway', sa.String(length=30), nullable=False, server_default='zarinpal'),
        sa.Column('paid_at', sa.DateTime(timezone=True), nullable=True),
        sa.Column('created_at', sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        sa.Column('updated_at', sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        sa.ForeignKeyConstraint(['course_id'], ['courses.id'], ondelete='CASCADE'),
        sa.ForeignKeyConstraint(['user_id'], ['users.id'], ondelete='CASCADE'),
        sa.PrimaryKeyConstraint('id'),
    )
    op.create_index(op.f('ix_course_payments_user_id'), 'course_payments', ['user_id'], unique=False)
    op.create_index(op.f('ix_course_payments_course_id'), 'course_payments', ['course_id'], unique=False)
    op.create_index(op.f('ix_course_payments_status'), 'course_payments', ['status'], unique=False)
    op.create_index(op.f('ix_course_payments_authority'), 'course_payments', ['authority'], unique=True)


def downgrade() -> None:
    op.drop_index(op.f('ix_course_payments_authority'), table_name='course_payments')
    op.drop_index(op.f('ix_course_payments_status'), table_name='course_payments')
    op.drop_index(op.f('ix_course_payments_course_id'), table_name='course_payments')
    op.drop_index(op.f('ix_course_payments_user_id'), table_name='course_payments')
    op.drop_table('course_payments')
    op.drop_column('courses', 'price_toman')
