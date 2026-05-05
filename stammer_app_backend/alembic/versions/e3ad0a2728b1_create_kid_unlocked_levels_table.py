"""create kid_unlocked_levels table

Revision ID: e3ad0a2728b1
Revises: dd38e932bccc
Create Date: 2025-11-26 12:26:29.471031

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = 'e3ad0a2728b1'
down_revision: Union[str, Sequence[str], None] = 'dd38e932bccc'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade():
    op.create_table(
        'kid_unlocked_levels',
        sa.Column('id', sa.Integer(), primary_key=True),
        sa.Column('kid_id', sa.Integer(), nullable=False),
        sa.Column('level', sa.Integer(), nullable=False),
        sa.Column('unlocked_at', sa.DateTime(timezone=True), server_default=sa.func.now()),

        sa.ForeignKeyConstraint(['kid_id'], ['kids.id']),
        sa.UniqueConstraint('kid_id', 'level', name='uq_kid_level')
    )

def downgrade():
    op.drop_table('kid_unlocked_levels')