from typing import Annotated
from pydantic import BeforeValidator


def _coerce_uuid_to_str(value: object) -> object:
    if value is None or isinstance(value, str):
        return value
    return str(value)


StrId = Annotated[str, BeforeValidator(_coerce_uuid_to_str)]
