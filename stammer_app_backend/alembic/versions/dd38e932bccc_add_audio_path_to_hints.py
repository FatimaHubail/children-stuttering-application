"""Add audio_path to hints

Revision ID: dd38e932bccc
Revises: d6f5111f8331
Create Date: 2025-11-07 00:18:04.818124

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = 'dd38e932bccc'
down_revision: Union[str, Sequence[str], None] = 'd6f5111f8331'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade():
    op.add_column('hints', sa.Column('audio_path', sa.Text(), nullable=True))

def downgrade():
    op.drop_column('hints', 'audio_path')

