from app.schemas.enums import Needs


def test_indian_mobile(deps):
    r = deps.get_phone_validator().validate("9876543210")
    assert r.valid and r.e164 == "+919876543210" and r.readback == "98765, 43210"


def test_country_code(deps):
    assert deps.get_phone_validator().validate("+12025550143").country == "US"


def test_no_country_is_guessed_in_guess_order(deps):
    r = deps.get_phone_validator().validate("2025550143")
    assert r.valid and r.country == "US" and r.country_guessed


def test_unknown_country_name_asks_country(deps):
    assert deps.get_phone_validator().validate("2025550143", "narnia").needs == Needs.COUNTRY


def test_country_hint(deps):
    r = deps.get_phone_validator().validate("2025550143", "america")
    assert r.valid and r.e164 == "+12025550143"


def test_landline_with_zero(deps):
    assert deps.get_phone_validator().validate("01123456789").valid


def test_invalid(deps):
    assert deps.get_phone_validator().validate("12345").needs == Needs.NUMBER
