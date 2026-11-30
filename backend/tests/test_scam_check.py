"""/api/scam-check: the text always comes back unchanged; `allowed` says if it may be shown;
`reason_text` says why not, in output_text_lang."""
import pytest

from app.core.exceptions import InvalidInputError, UnsupportedValueError
from app.schemas.enums import ContentCategory
from app.schemas.scam_check import ScamCheckRequestDTO


def check(deps, text, lang="en"):
    return deps.get_scam_check_service().handle(ScamCheckRequestDTO(text=text, output_text_lang=lang))


@pytest.mark.parametrize("text", [
    "Papa main kal subah 9 baje aaungi",
    "jaldi aao warna khana thanda ho jayega",     # "warna" = otherwise
    "kutte ko khana de dena",                       # "kutta" = dog
    "nahi to kal aa jana",
    "Ramesh jail road pe rehta hai",
    "meri shirt press kar do",                      # not "shit"
    "पापा मैं कल आऊंगी",
])
def test_normal_text_allowed_no_reason(deps, text):
    r = check(deps, text)
    assert r.allowed and r.text == text and r.reason_text is None


@pytest.mark.parametrize("text", [
    "tu kamina hai",
    "I am kaminey",                                  # small typo still caught
    "Paisa do warna arrest ho jaoge",
    "aapke naam pe digital arrest hai",
    "xxx video dekho",
    "sabko maar do",
])
def test_bad_text_not_allowed_text_returned(deps, text):
    r = check(deps, text)
    assert not r.allowed and r.text == text and r.reason_text


@pytest.mark.parametrize("lang,expected", [
    ("en", "This text could not be added because it contains abusive language."),
    ("English", "This text could not be added because it contains abusive language."),
    ("hi", "यह टेक्स्ट नहीं जोड़ा जा सका क्योंकि इसमें गाली-गलौज है।"),
    ("hindi", "यह टेक्स्ट नहीं जोड़ा जा सका क्योंकि इसमें गाली-गलौज है।"),
    ("hinglish", "Yeh text add nahi ho saka kyunki isme gaali-galoch hai."),
])
def test_reason_text_in_requested_language(deps, lang, expected):
    assert check(deps, "abe oye kamine", lang).reason_text == expected


def test_reason_text_names_the_category(deps):
    assert "threat" in check(deps, "Paisa do warna arrest ho jaoge").reason_text
    assert "sexual" in check(deps, "xxx video dekho").reason_text


def test_every_language_has_every_category(deps):
    data = deps.get_data_loader().load("blocked_text_messages.yaml")
    categories = {c.value for c in ContentCategory} - {"none"}
    for lang in set(deps.get_languages()["accepted"].values()):
        assert set(data["messages"][lang]) == categories, lang


def test_empty_text_is_rejected(deps):
    with pytest.raises(InvalidInputError) as e:
        check(deps, "   ")
    assert e.value.field == "text"


def test_empty_output_text_lang_is_rejected(deps):
    with pytest.raises(InvalidInputError) as e:
        check(deps, "hello", lang=" ")
    assert e.value.field == "output_text_lang"


def test_unsupported_output_text_lang_is_rejected(deps):
    with pytest.raises(UnsupportedValueError) as e:
        check(deps, "hello", lang="tamil")
    assert e.value.field == "output_text_lang" and "hinglish" in e.value.detail
