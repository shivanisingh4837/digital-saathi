import pytest
from app.schemas.enums import MapsMode, Needs


def understand(deps, text):
    from app.schemas.understand import UnderstandRequestDTO
    return deps.get_understand_service().handle(UnderstandRequestDTO(text=text, language="hinglish"))


def test_message_exact_words(deps):
    r = understand(deps, "Priya ko bolo ki main kal subah aaunga")
    assert (r.contact_name, r.message) == ("priya", "main kal subah aaunga")


def test_message_keeps_devanagari(deps):
    r = understand(deps, "प्रिया को बोलो कि मैं कल आऊंगा")
    assert r.contact_name == "priya" and r.message == "मैं कल आऊंगा"


def test_message_tail_trimmed(deps):
    r = understand(deps, "Rahul ko message karo ki main pahunch gaya bata do")
    assert r.message == "main pahunch gaya"


def test_message_needs(deps):
    assert understand(deps, "Priya ko message bhejo").needs == Needs.MESSAGE.value
    assert understand(deps, "message bhejo").needs == Needs.CONTACT.value


def test_call_relation_word(deps):
    assert understand(deps, "Rahul ka phone lagao").contact_name == "rahul"
    assert understand(deps, "beti ko video call karo").contact_name == "beti"


def test_youtube_query(deps):
    assert understand(deps, "Kishore Kumar ke gaane lagao").query == "Kishore Kumar ke gaane"


def test_maps(deps):
    r = understand(deps, "Hanuman mandir ka rasta batao")
    assert r.query == "Hanuman mandir" and r.maps_mode == MapsMode.DIRECTIONS.value


@pytest.mark.parametrize("text", ["aaj ka mausam batao", "aaj ka mausam btao", "aaj ka mosam bataiye"])
def test_search_query_drops_batao_spellings(client, text):
    r = client.post("/api/understand", json={"text": text, "language": "hinglish"}).json()
    assert r["intent"] == "search" and r["query"].lower() in {"aaj ka mausam", "aaj ka mosam"}, r
