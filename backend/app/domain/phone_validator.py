"""Validates phone numbers for any country using Google's libphonenumber
(Python package `phonenumbers`, offline, no key)."""
from __future__ import annotations

import phonenumbers
from phonenumbers import NumberParseException, PhoneNumberFormat, PhoneNumberType

from app.schemas.enums import Needs
from app.domain.models import PhoneResult

_ALLOWED_TYPES = {
    PhoneNumberType.MOBILE,
    PhoneNumberType.FIXED_LINE,
    PhoneNumberType.FIXED_LINE_OR_MOBILE,
}


class PhoneValidator:
    def __init__(self, country_names: dict[str, str], default_region: str = "IN",
                 guess_order: list[str] | None = None):
        # spoken country name -> ISO region, e.g. {"america": "US", "dubai": "AE"}
        self.country_names = {k.lower(): v.upper() for k, v in country_names.items()}
        self.default_region = default_region
        self.guess_order = [r.upper() for r in (guess_order or [])]

    def region_for(self, spoken: str | None) -> str | None:
        if not spoken:
            return None
        key = spoken.strip().lower()
        if key in self.country_names:
            return self.country_names[key]
        for name, region in self.country_names.items():   # "america ka", "dubai wala"
            if name in key.split():
                return region
        return None

    def validate(self, digits: str, country_hint: str | None = None) -> PhoneResult:
        if not digits or len(digits.lstrip("+")) < 6:
            return PhoneResult(valid=False, needs=Needs.NUMBER)

        # 1) Explicit country code (+..)
        if digits.startswith("+"):
            return self._try(digits, None) or PhoneResult(valid=False, needs=Needs.NUMBER)

        # 2) Country named by the elder
        if country_hint:
            region = self.region_for(country_hint)
            if region is None:
                return PhoneResult(valid=False, needs=Needs.COUNTRY)
            return self._try(digits, region) or PhoneResult(valid=False, needs=Needs.NUMBER)

        # 3) India first. A plain 10-digit number must be a mobile (starts 6-9);
        #    a landline is accepted only with its leading 0 (STD code), e.g. 011...
        candidate = digits
        had_trunk_zero = len(candidate) == 11 and candidate.startswith("0")
        if had_trunk_zero:
            candidate = candidate[1:]
        if len(candidate) == 12 and candidate.startswith("91"):
            candidate = candidate[2:]
        result = self._try(candidate, self.default_region)
        if result and (had_trunk_zero or candidate[:1] in "6789"):
            return result

        # 4) No country given: guess. First country in guess_order where the number is valid,
        #    then any other country. The app should read it back before saving.
        guessed = self.guess(digits)
        if guessed:
            return guessed

        # 5) Valid nowhere -> the digits are wrong; ask for the number again
        return PhoneResult(valid=False, needs=Needs.NUMBER)

    def guess(self, digits: str) -> PhoneResult | None:
        others = sorted(set(phonenumbers.SUPPORTED_REGIONS) - set(self.guess_order) - {self.default_region})
        for region in [*self.guess_order, *others]:
            result = self._try(digits, region)
            if result:
                result.country_guessed = True
                return result
        return None

    # ---- helpers --------------------------------------------------------------
    def _try(self, number: str, region: str | None) -> PhoneResult | None:
        try:
            parsed = phonenumbers.parse(number, region)
        except NumberParseException:
            return None
        if not phonenumbers.is_valid_number(parsed):
            return None
        if phonenumbers.number_type(parsed) not in _ALLOWED_TYPES:
            return None   # premium-rate, shared-cost, short codes...
        e164 = phonenumbers.format_number(parsed, PhoneNumberFormat.E164)
        national = phonenumbers.format_number(parsed, PhoneNumberFormat.NATIONAL)
        return PhoneResult(
            valid=True,
            e164=e164,
            country=phonenumbers.region_code_for_number(parsed),
            readback=self._readback(national),
        )

    @staticmethod
    def _readback(national: str) -> str:
        """'098765 43210' -> '98765, 43210' (groups spoken with pauses)."""
        groups = [g.strip("()-") for g in national.replace("-", " ").split() if g.strip("()-")]
        if groups and groups[0].startswith("0") and len(groups[0]) > 1:
            groups[0] = groups[0][1:]
        return ", ".join(groups)
