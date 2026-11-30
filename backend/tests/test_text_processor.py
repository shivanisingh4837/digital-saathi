def test_roman_and_devanagari_align(deps):
    t = deps.get_text_processor().tokenize("प्रिया को बोलो कि मैं कल आऊंगा!")
    assert t.norm[:4] == ["priya", "ko", "bolo", "ki"]
    assert len(t.original) == len(t.norm)
    assert t.original[-1] == "आऊंगा"          # punctuation stripped, script kept


def test_spelling_variants(deps):
    assert deps.get_text_processor().tokenize("Msg bhejo WhatsAp pe").norm == ["message", "bhejo", "whatsapp", "pe"]


def test_english_o_and_nukta(deps):
    assert deps.get_text_processor().normalize_text("कॉल फ़ोन") == "call phone"
