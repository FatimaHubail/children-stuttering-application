"""Add sentence_count to stories and progress tracking columns

Revision ID: 8d24ac38977c
Revises: 7cdafca3f015
Create Date: 2025-10-23 20:28:44.978405

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = '8d24ac38977c'
down_revision: Union[str, Sequence[str], None] = '7cdafca3f015'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade():
    # --- Add sentence_count to stories ---
    op.add_column('stories', sa.Column('sentence_count', sa.Integer(), server_default='0'))

    # --- Add progress tracking to kid_story_progress ---
    op.add_column('kid_story_progress', sa.Column('current_sentence_id', sa.Integer(), nullable=True))
    op.add_column('kid_story_progress', sa.Column('progress_percentage', sa.Float(), server_default='0.0'))

    # Foreign key for story_sentences
    op.create_foreign_key(
        'fk_progress_sentence',
        'kid_story_progress', 'story_sentences',
        ['current_sentence_id'], ['id'],
        ondelete='SET NULL'
    )


def downgrade():
    op.drop_constraint('fk_progress_sentence', 'kid_story_progress', type_='foreignkey')
    op.drop_column('kid_story_progress', 'current_sentence_id')
    op.drop_column('kid_story_progress', 'progress_percentage')
    op.drop_column('stories', 'sentence_count')