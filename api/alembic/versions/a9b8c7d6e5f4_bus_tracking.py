"""bus tracking fleet

Revision ID: a9b8c7d6e5f4
Revises: f1a2b3c4d5e6
Create Date: 2026-12-03 23:10:00.000000

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


revision: str = 'a9b8c7d6e5f4'
down_revision: Union[str, None] = 'f1a2b3c4d5e6'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.create_table(
        'bus_routes',
        sa.Column('id', sa.String(length=36), nullable=False),
        sa.Column('name', sa.String(length=160), nullable=False),
        sa.Column('number', sa.String(length=60), nullable=False),
        sa.Column('geometry', sa.JSON(), nullable=False),
        sa.Column('stops', sa.JSON(), nullable=False),
        sa.Column('is_active', sa.Boolean(), nullable=False, server_default=sa.true()),
        sa.Column('created_at', sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        sa.Column('updated_at', sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        sa.PrimaryKeyConstraint('id'),
    )
    op.create_index(op.f('ix_bus_routes_number'), 'bus_routes', ['number'], unique=True)

    op.create_table(
        'buses',
        sa.Column('id', sa.String(length=36), nullable=False),
        sa.Column('license_plate', sa.String(length=30), nullable=False),
        sa.Column('color', sa.String(length=60), nullable=False, server_default=sa.text("''")),
        sa.Column('model', sa.String(length=120), nullable=False, server_default=sa.text("''")),
        sa.Column('vehicle_identifier', sa.String(length=80), nullable=False),
        sa.Column('route_id', sa.String(length=36), nullable=False),
        sa.Column('is_active', sa.Boolean(), nullable=False, server_default=sa.true()),
        sa.Column('created_at', sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        sa.Column('updated_at', sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        sa.ForeignKeyConstraint(['route_id'], ['bus_routes.id'], ondelete='RESTRICT'),
        sa.PrimaryKeyConstraint('id'),
    )
    op.create_index(op.f('ix_buses_license_plate'), 'buses', ['license_plate'], unique=True)
    op.create_index(op.f('ix_buses_vehicle_identifier'), 'buses', ['vehicle_identifier'], unique=True)
    op.create_index(op.f('ix_buses_route_id'), 'buses', ['route_id'], unique=False)

    op.create_table(
        'bus_drivers',
        sa.Column('id', sa.String(length=36), nullable=False),
        sa.Column('full_name', sa.String(length=160), nullable=False),
        sa.Column('driver_code', sa.String(length=40), nullable=False),
        sa.Column('phone', sa.String(length=20), nullable=False, server_default=sa.text("''")),
        sa.Column('password_hash', sa.String(length=255), nullable=False),
        sa.Column('bus_id', sa.String(length=36), nullable=False),
        sa.Column('is_active', sa.Boolean(), nullable=False, server_default=sa.true()),
        sa.Column('tracking_active', sa.Boolean(), nullable=False, server_default=sa.false()),
        sa.Column('tracking_started_at', sa.DateTime(timezone=True), nullable=True),
        sa.Column('last_location_at', sa.DateTime(timezone=True), nullable=True),
        sa.Column('token_version', sa.Integer(), nullable=False, server_default='0'),
        sa.Column('created_at', sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        sa.Column('updated_at', sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        sa.ForeignKeyConstraint(['bus_id'], ['buses.id'], ondelete='RESTRICT'),
        sa.PrimaryKeyConstraint('id'),
    )
    op.create_index(op.f('ix_bus_drivers_driver_code'), 'bus_drivers', ['driver_code'], unique=True)
    op.create_index(op.f('ix_bus_drivers_bus_id'), 'bus_drivers', ['bus_id'], unique=True)

    op.create_table(
        'bus_locations',
        sa.Column('id', sa.String(length=36), nullable=False),
        sa.Column('driver_id', sa.String(length=36), nullable=False),
        sa.Column('bus_id', sa.String(length=36), nullable=False),
        sa.Column('latitude', sa.Float(), nullable=False),
        sa.Column('longitude', sa.Float(), nullable=False),
        sa.Column('accuracy', sa.Float(), nullable=True),
        sa.Column('speed', sa.Float(), nullable=True),
        sa.Column('heading', sa.Float(), nullable=True),
        sa.Column('altitude', sa.Float(), nullable=True),
        sa.Column('recorded_at', sa.DateTime(timezone=True), nullable=False),
        sa.Column('created_at', sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        sa.ForeignKeyConstraint(['bus_id'], ['buses.id'], ondelete='CASCADE'),
        sa.ForeignKeyConstraint(['driver_id'], ['bus_drivers.id'], ondelete='CASCADE'),
        sa.PrimaryKeyConstraint('id'),
    )
    op.create_index(op.f('ix_bus_locations_driver_id'), 'bus_locations', ['driver_id'], unique=False)
    op.create_index(op.f('ix_bus_locations_bus_id'), 'bus_locations', ['bus_id'], unique=False)
    op.create_index(op.f('ix_bus_locations_recorded_at'), 'bus_locations', ['recorded_at'], unique=False)


def downgrade() -> None:
    op.drop_index(op.f('ix_bus_locations_recorded_at'), table_name='bus_locations')
    op.drop_index(op.f('ix_bus_locations_bus_id'), table_name='bus_locations')
    op.drop_index(op.f('ix_bus_locations_driver_id'), table_name='bus_locations')
    op.drop_table('bus_locations')
    op.drop_index(op.f('ix_bus_drivers_bus_id'), table_name='bus_drivers')
    op.drop_index(op.f('ix_bus_drivers_driver_code'), table_name='bus_drivers')
    op.drop_table('bus_drivers')
    op.drop_index(op.f('ix_buses_route_id'), table_name='buses')
    op.drop_index(op.f('ix_buses_vehicle_identifier'), table_name='buses')
    op.drop_index(op.f('ix_buses_license_plate'), table_name='buses')
    op.drop_table('buses')
    op.drop_index(op.f('ix_bus_routes_number'), table_name='bus_routes')
    op.drop_table('bus_routes')
