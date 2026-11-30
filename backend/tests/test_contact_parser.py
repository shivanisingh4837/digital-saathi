from app.schemas.contact import ContactParseRequestDTO


def parse(deps, text, hint=None):
    return deps.get_contact_service().handle(ContactParseRequestDTO(text=text, country_hint=hint))


def test_spoken_hindi_digits(deps):
    r = parse(deps, "Sharma ji ka number jodo nau aath saat chhe paanch chaar teen do ek shunya")
    assert r.valid and r.name == "Sharma Ji" and r.phone_e164 == "+919876543210"


def test_double_and_plus(deps):
    r = parse(deps, "Ravi ka number plus nau ek double nau aath saat chhe paanch chaar teen do ek")
    assert r.phone_e164 == "+919987654321"


def test_verb_do_is_not_two(deps):
    r = parse(deps, "number jod do 98765 43210")
    assert r.phone_e164 == "+919876543210" and r.needs == "contact"


def test_no_country_given_is_guessed(deps):
    r = parse(deps, "moniya ka number add krdo 5677886777")
    assert r.valid and r.country == "US" and r.country_guessed and r.phone_e164 == "+15677886777"
    assert r.name == "Moniya"


def test_given_country_is_used_not_guessed(deps):
    r = parse(deps, "Sunil ka number jodo 2025550143", "America")
    assert r.valid and r.country == "US" and not r.country_guessed and r.phone_e164 == "+12025550143"


def test_given_country_beats_the_guess(deps):
    # 2079460000 is a London number; guessing alone would try the US first.
    r = parse(deps, "Raj ka number 2079460000", "England")
    assert r.valid and r.country == "GB" and not r.country_guessed


def test_indian_mobile_is_not_a_guess(deps):
    r = parse(deps, "Priya ka number 9876543210")
    assert r.country == "IN" and not r.country_guessed


def test_country_code_is_not_a_guess(deps):
    r = parse(deps, "Sam ka number plus ek paanch chhe saat saat aath aath chhe saat saat saat")
    assert r.valid and r.country == "US" and not r.country_guessed


def test_unknown_country_name_asks_country(deps):
    assert parse(deps, "Sunil ka number 2025550143", "Narnia").needs == "country"


def test_valid_nowhere_asks_number_again(deps):
    r = parse(deps, "Priya ka number 12345")
    assert not r.valid and r.needs == "number"


def test_missing_number(deps):
    assert parse(deps, "Sharma ji ka number jodo").needs == "number"


import pytest

from app.core.exceptions import InvalidInputError


@pytest.mark.parametrize("text,name", [
    ("Sharma ji ka number jodo 9876543210", "Sharma Ji"),
    ("Priya ka number save karo 9876543210", "Priya"),
    ("beti ka number 98765 43210", "Beti"),
    ("doodhwale ka number 9876543210 save kr do", "Doodhwale"),
    ("mera beta ka contact 9876543210", "Beta"),
    ("is number ko Priya naam se save karo 9876543210", "Priya"),
    ("9876543210 Gupta ji naam se save kar do", "Gupta Ji"),
])
def test_name_from_pattern(deps, text, name):
    r = parse(deps, text)
    assert r.valid and r.name == name and r.needs is None and r.phone_e164 == "+919876543210"


@pytest.mark.parametrize("text", [
    "mujhe ek 9876543210 ka contact add krna h",     # "ek" = "a", not the digit 1
    "ek 9876543210 save karo",
    "number jod do 9876543210",
])
def test_no_name_means_ask_for_it(deps, text):
    r = parse(deps, text)
    assert r.valid and r.name is None and r.needs == "contact" and r.phone_e164 == "+919876543210"


def test_ek_inside_spoken_number_is_still_one(deps):
    r = parse(deps, "Ravi ka number nau aath saat chhe paanch chaar teen do ek shunya")
    assert r.phone_e164 == "+919876543210"


def test_short_number_is_guessed_and_flagged(deps):
    r = parse(deps, "mujhe ek 56789027 ka contact add krna h")
    assert r.name is None and (not r.valid or r.country_guessed)


def test_empty_text_is_rejected(deps):
    with pytest.raises(InvalidInputError) as e:
        parse(deps, "  ")
    assert e.value.field == "text"


def test_empty_country_hint_is_ignored(deps):
    assert parse(deps, "Priya ka number 9876543210", hint="  ").valid


def test_logs_never_contain_number_or_name(deps, caplog):
    import logging
    with caplog.at_level(logging.DEBUG):
        parse(deps, "Priya ka number 9876543210")
    assert "9876543210" not in caplog.text and "Priya" not in caplog.text and "contact: done" in caplog.text
