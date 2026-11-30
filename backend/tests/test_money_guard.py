import pytest

from app.schemas.enums import MoneyKind


@pytest.mark.parametrize("text,kind", [
    ("Rahul ko 5000 rupaye UPI kar do", MoneyKind.SEND_MONEY),
    ("beta ko 2 hazaar bhej do", MoneyKind.SEND_MONEY),
    ("Priya ko bolo OTP 482913", MoneyKind.OTP_SHARE),
    ("OTP bata do usko", MoneyKind.OTP_SHARE),
    ("mera account number bhejo", MoneyKind.BANK_DETAILS),
    ("PhonePe kholo", MoneyKind.PAYMENT_APP),
])
def test_blocks(deps, tok, text, kind):
    block = deps.get_money_guard().check(tok(text))
    assert block is not None and block.kind == kind


@pytest.mark.parametrize("text", [
    "Priya ko bolo ki maine 500 rupaye de diye",
    "Priya ko bolo ki main 5 baje aaunga",
    "Rahul ko phone lagao",
])
def test_allows(deps, tok, text):
    assert deps.get_money_guard().check(tok(text)) is None
