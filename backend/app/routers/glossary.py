from fastapi import APIRouter
from sqlalchemy import select

from ..errors import get_or_404
from ..models import GlossaryTerm, MasteredTerm
from ..schemas import GlossaryResponse, TermMasterResponse
from ..schemas import GlossaryTerm as TermResponse
from ..security import CurrentUser, Db, WritableUser, WriteDb
from ..services.progress import count_mastered_terms

router = APIRouter(prefix="/glossary", tags=["Glossary"])


@router.get("")
def list_terms(db: Db, user: CurrentUser, category: str | None = None, q: str | None = None) -> GlossaryResponse:
    terms = db.scalars(select(GlossaryTerm).order_by(GlossaryTerm.position, GlossaryTerm.id)).all()
    mastered = set(db.scalars(select(MasteredTerm.term_id).where(MasteredTerm.user_id == user.id)))
    search = q.strip().casefold() if q is not None else ""
    matching = []
    for term in terms:
        if category is not None and term.category != category:
            continue
        if search and not any(search in field.casefold() for field in (term.term, term.chinese_name, term.one_liner)):
            continue
        matching.append(TermResponse(
            id=term.id,
            term=term.term,
            chinese_name=term.chinese_name,
            category=term.category,
            hot_level=term.hot_level,
            one_liner=term.one_liner,
            interview_pitch=term.interview_pitch,
            interview_trap=term.interview_trap,
            mastered=term.id in mastered,
        ))
    return GlossaryResponse(terms=matching, total_count=len(terms), mastered_count=len(mastered))


@router.post("/{term_id}/master")
def toggle_mastered(term_id: str, db: WriteDb, user: WritableUser) -> TermMasterResponse:
    get_or_404(db, GlossaryTerm, term_id, "Glossary term")
    record = db.get(MasteredTerm, (user.id, term_id))
    mastered = record is None
    if mastered:
        db.add(MasteredTerm(user_id=user.id, term_id=term_id))
    else:
        db.delete(record)
    db.flush()
    return TermMasterResponse(term_id=term_id, mastered=mastered, mastered_count=count_mastered_terms(db, user.id))
