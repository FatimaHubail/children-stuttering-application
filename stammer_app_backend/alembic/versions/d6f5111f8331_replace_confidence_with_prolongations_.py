"""replace confidence with prolongations in speech_attempts

Revision ID: d6f5111f8331
Revises: 8d24ac38977c
Create Date: 2025-10-25 20:09:01.922587

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = 'd6f5111f8331'
down_revision: Union[str, Sequence[str], None] = '8d24ac38977c'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade():
    op.add_column('speech_attempts', sa.Column('prolongations', sa.Integer(), nullable=True))
    op.drop_column('speech_attempts', 'confidence')

def downgrade():
    op.add_column('speech_attempts', sa.Column('confidence', sa.Float(), nullable=True))
    op.drop_column('speech_attempts', 'prolongations')
